/**
 * Installation tokens for a GitHub App, narrowed to one repository with
 * Contents: read. This is the preferred credential (docs/content-pipeline.md):
 * it expires after an hour, is scoped by GitHub to the app's installation,
 * and is requested here with read-only permission for a single repository.
 *
 * The app's private key stays in a server environment variable. The JWT that
 * proves the app's identity is signed here with node:crypto and sent only to
 * GitHub's token endpoint.
 */
import { createPrivateKey, createSign, type KeyObject } from "node:crypto";
import { ContentSourceError } from "./errors.ts";
import type { TokenSource } from "./github-provider.ts";

export interface GitHubAppTokenOptions {
  appId: string;
  installationId: string;
  privateKeyPem: string;
  /** Repository name (without owner) the token is limited to. */
  repository: string;
  fetch?: typeof fetch;
  baseUrl?: string;
  now?: () => number;
  timeoutMs?: number;
}

function base64url(input: string | Buffer): string {
  return Buffer.from(input).toString("base64").replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");
}

/** The app JWT GitHub asks for: RS256, issued 60 s in the past, valid 9 minutes. */
export function appJwt(appId: string, key: KeyObject, nowMs: number): string {
  const iat = Math.floor(nowMs / 1000) - 60;
  const header = base64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const payload = base64url(JSON.stringify({ iat, exp: iat + 540, iss: appId }));
  const signer = createSign("RSA-SHA256");
  signer.update(`${header}.${payload}`);
  return `${header}.${payload}.${base64url(signer.sign(key))}`;
}

export function gitHubAppTokenSource(options: GitHubAppTokenOptions): TokenSource {
  if (!/^[0-9]{1,12}$/.test(options.appId) || !/^[0-9]{1,15}$/.test(options.installationId)) {
    throw new ContentSourceError("not_configured", "The GitHub App id and installation id must be numbers.");
  }
  if (!/^[A-Za-z0-9_.-]{1,100}$/.test(options.repository)) {
    throw new ContentSourceError("not_configured", "Invalid content repository name.");
  }
  let key: KeyObject;
  try {
    // Environment variables often carry the PEM with literal "\n".
    key = createPrivateKey(options.privateKeyPem.replace(/\\n/g, "\n"));
  } catch {
    throw new ContentSourceError("not_configured", "The GitHub App private key could not be read.");
  }
  const fetchImpl = options.fetch ?? fetch;
  const baseUrl = (options.baseUrl ?? "https://api.github.com").replace(/\/$/, "");
  const now = options.now ?? Date.now;
  const timeoutMs = options.timeoutMs ?? 10_000;
  let cached: { token: string; expiresAt: number } | null = null;

  return async () => {
    if (cached && cached.expiresAt - now() > 5 * 60_000) return cached.token;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    let response: Response;
    try {
      response = await fetchImpl(`${baseUrl}/app/installations/${options.installationId}/access_tokens`, {
        method: "POST",
        headers: {
          Accept: "application/vnd.github+json",
          Authorization: `Bearer ${appJwt(options.appId, key, now())}`,
          "X-GitHub-Api-Version": "2022-11-28",
          "User-Agent": "euee-content-studio",
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ repositories: [options.repository], permissions: { contents: "read" } }),
        redirect: "error",
        signal: controller.signal,
        cache: "no-store",
      });
    } catch {
      throw new ContentSourceError(controller.signal.aborted ? "timeout" : "unavailable", "GitHub did not issue a content repository token.");
    } finally {
      clearTimeout(timer);
    }
    if (response.status === 401) throw new ContentSourceError("unauthorized", "GitHub refused the app credential.");
    if (response.status === 403 || response.status === 404 || response.status === 422) {
      throw new ContentSourceError("forbidden", "The GitHub App is not installed on the content repository with read access.");
    }
    if (!response.ok) throw new ContentSourceError("unavailable", `GitHub did not issue a token (HTTP ${response.status}).`);
    let body: { token?: unknown; expires_at?: unknown; permissions?: Record<string, unknown> };
    try {
      body = await response.json();
    } catch {
      throw new ContentSourceError("invalid_response", "GitHub returned an unreadable token response.");
    }
    if (typeof body.token !== "string" || typeof body.expires_at !== "string") {
      throw new ContentSourceError("invalid_response", "GitHub returned an unexpected token response.");
    }
    // Refuse a token that can do more than read contents (and metadata,
    // which every installation token carries).
    const permissions = body.permissions ?? {};
    const extra = Object.entries(permissions).filter(([name, level]) => !(name === "contents" && level === "read") && !(name === "metadata" && level === "read"));
    if (permissions.contents !== "read" || extra.length > 0) {
      throw new ContentSourceError("forbidden", "The issued token is not limited to reading contents; refusing to use it.");
    }
    const expiresAt = Date.parse(body.expires_at);
    cached = { token: body.token, expiresAt: Number.isFinite(expiresAt) ? expiresAt : now() + 30 * 60_000 };
    return cached.token;
  };
}
