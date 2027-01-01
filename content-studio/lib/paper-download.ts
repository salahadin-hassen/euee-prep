/**
 * Controlled per-paper downloads (docs/content-delivery-security.md, "Controlled
 * download endpoint").
 *
 * Today the public catalog hands out a signed URL for every paper in one
 * response. In "controlled" mode it hands out a stable link to
 * `GET /api/papers/{packId}/{version}/download` instead. That endpoint:
 *
 *   - checks the paper exists,
 *   - records the download and applies rate limits in Postgres
 *     (`record_paper_download`, migration 20261222000003),
 *   - answers with a 302 to a 60-second signed URL: the copy on R2 when it is
 *     there and whole, otherwise Supabase Storage (lib/fast-storage.ts).
 *
 * The app's HTTP client follows redirects, so every installed version works
 * without an update. Nothing here needs an account, and downloaded papers stay
 * offline on the device.
 *
 * All logic lives here, free of Next.js, so node tests run the real thing;
 * `app/api/papers/[packId]/[version]/download/route.ts` only adapts it.
 */

import { createHmac } from "node:crypto";
import { authorizePaper, paperAccessMode, supabaseAccessDeps, type AccessDeps } from "./access-control.ts";
import { writeBlockedMessage } from "./deployment-mode.ts";
import type { FastStorage } from "./fast-storage.ts";
import { hiddenContent } from "./hidden-content.ts";
import { PUBLISHED_PAPERS_BUCKET, publishedPaperStoragePath } from "./published-papers.ts";

type Env = Record<string, string | undefined>;

/** Lifetime of the signed URL behind the redirect. Only has to cover the redirect hop. */
export const DOWNLOAD_REDIRECT_TTL_SECONDS = 60;

/**
 * Limits. Per-network limits are generous because a whole school class shares
 * one public IP; per-install limits are tighter because each phone has its own
 * id. A student fetching every paper of their stream (about 26) stays far below
 * both.
 */
export const DOWNLOAD_LIMITS = {
  perNetworkPerHour: 600,
  perInstallPerHour: 60,
  perInstallPerDay: 200,
} as const;

/** How the catalog's `download_url` is built. */
export type CatalogDownloadMode = "signed" | "controlled";

/**
 * `CATALOG_DOWNLOAD_MODE=controlled` turns the new endpoint on. Anything else,
 * including unset, keeps today's behaviour (a signed URL per paper), so this
 * code can ship without changing production.
 */
export function catalogDownloadMode(env: Env = process.env): CatalogDownloadMode {
  return env.CATALOG_DOWNLOAD_MODE === "controlled" ? "controlled" : "signed";
}

/** Stable path of the controlled download for one paper version. */
export function paperDownloadPath(packId: string, packVersion: string): string {
  return `/api/papers/${encodeURIComponent(packId)}/${encodeURIComponent(packVersion)}/download`;
}

const PACK_ID = /^[a-z0-9][a-z0-9_-]{0,119}$/;
const VERSION = /^[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}$/;
const INSTALL_ID = /^[A-Za-z0-9-]{8,64}$/;

/** Validates the route parameters; same rules as the catalog table's checks. */
export function parseDownloadParams(
  packId: string,
  version: string,
): { packId: string; version: string } | null {
  if (!PACK_ID.test(packId) || !VERSION.test(version)) return null;
  return { packId, version };
}

/**
 * The caller's public IP. On Vercel the platform sets `x-forwarded-for` itself
 * (the first entry is the client), so a client cannot pick its own value there.
 */
export function clientIp(headers: Headers): string {
  const forwarded = headers.get("x-forwarded-for");
  if (forwarded) {
    const first = forwarded.split(",")[0]?.trim();
    if (first) return first;
  }
  return headers.get("x-real-ip")?.trim() || "unknown";
}

/**
 * Keyed hash so the log never stores an IP address or install id. The key is
 * `DOWNLOAD_LOG_SECRET`, falling back to the service key (already a server-only
 * secret; HMAC does not reveal it). Without any key the hash would be
 * reversible for IPv4, so refuse.
 */
export function pseudonym(kind: "ip" | "install" | "phone", value: string, env: Env = process.env): string {
  const key = env.DOWNLOAD_LOG_SECRET || env.SUPABASE_SERVICE_ROLE_KEY;
  if (!key) throw new Error("DOWNLOAD_LOG_SECRET (or the service key) is required to log downloads");
  return createHmac("sha256", key).update(`${kind}:${value}`).digest("hex").slice(0, 32);
}

/** The app's anonymous install id, when a new app sends one. Old apps send nothing. */
export function installIdFrom(headers: Headers): string | null {
  const raw = headers.get("x-install-id")?.trim();
  return raw && INSTALL_ID.test(raw) ? raw : null;
}

/** The narrow slice of the Supabase client this endpoint uses. */
export interface DownloadDeps {
  findPaper(packId: string, version: string): Promise<{ found: boolean; error?: boolean; sizeBytes?: number }>;
  recordDownload(args: {
    packId: string;
    version: string;
    clientHash: string;
    installHash: string | null;
  }): Promise<{ allowed: boolean; reason: string | null } | { error: true }>;
  /** A link to the original on Supabase. */
  signUrl(storagePath: string, ttlSeconds: number): Promise<string | null>;
  /** The copy on R2; null or absent when R2 is not set up. */
  fast?: FastStorage | null;
  /** Logged when the limiter is unavailable and the download goes ahead anyway. */
  warn(message: string): void;
  /** Paper tiers and entitlements; used unless PAPER_ACCESS_MODE=open. */
  access?: AccessDeps;
}

export interface DownloadResponse {
  status: number;
  headers: Record<string, string>;
  body: Record<string, unknown> | null;
}

const NO_STORE = { "Cache-Control": "no-store" };

function json(status: number, body: Record<string, unknown>, extra: Record<string, string> = {}): DownloadResponse {
  return { status, headers: { ...NO_STORE, ...extra }, body };
}

/**
 * Handles one download request. Order matters:
 *  1. read-only deployments (previews) refuse: they share production data and
 *     must neither hand out papers nor write to the download log;
 *  2. bad parameters → 400, unknown paper → 404 (nothing logged);
 *  3. unless PAPER_ACCESS_MODE=open: a paid paper needs a verified account
 *     with the lifetime entitlement → otherwise 401/403 (nothing signed);
 *  4. record + rate limit; over a limit → 429 with Retry-After;
 *  5. 302 to a short signed URL.
 *
 * If the limiter itself fails (database hiccup) the download is still served:
 * students must not lose access because logging is down. That gap is logged.
 */
export async function handlePaperDownload(
  rawPackId: string,
  rawVersion: string,
  headers: Headers,
  deps: DownloadDeps,
  env: Env = process.env,
): Promise<DownloadResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return json(403, { error: blocked }, { "X-Studio-Read-Only": "1" });

  const params = parseDownloadParams(rawPackId, rawVersion);
  if (!params) return json(400, { error: "Invalid paper or version." });

  // Asked together, judged in order: a student waits for each round trip.
  const tiered = paperAccessMode(env) === "tiered";
  const [paper, decision] = await Promise.all([
    deps.findPaper(params.packId, params.version),
    tiered && deps.access ? authorizePaper(params.packId, headers, deps.access) : null,
  ]);
  if (paper.error) return json(502, { error: "Could not load the paper." });
  if (!paper.found) return json(404, { error: "This paper version is not available." });

  if (tiered) {
    if (!decision) return json(502, { error: "Could not check access to this paper." });
    if (!decision.allowed) {
      return json(decision.status, { error: decision.error, reason: decision.reason });
    }
  }

  const installId = installIdFrom(headers);
  const verdict = await deps.recordDownload({
    packId: params.packId,
    version: params.version,
    clientHash: pseudonym("ip", clientIp(headers), env),
    installHash: installId ? pseudonym("install", installId, env) : null,
  });

  if ("error" in verdict) {
    deps.warn(`download limiter unavailable; served ${params.packId}@${params.version} unlogged`);
  } else if (!verdict.allowed) {
    const retryAfter = verdict.reason === "install_day" ? 3600 : 600;
    return json(
      429,
      { error: "Too many downloads right now. Try again in a few minutes.", reason: verdict.reason },
      { "Retry-After": String(retryAfter) },
    );
  }

  const url = await downloadLink(deps, publishedPaperStoragePath(params.packId, params.version), paper.sizeBytes, headers);
  if (!url) return json(502, { error: "Could not prepare the download." });

  return { status: 302, headers: { ...NO_STORE, Location: url }, body: null };
}

/** The app sends this after the first link failed on the phone. */
export const BACKUP_HEADER = "x-download-source";

/** The best link right now: R2 when it surely works, otherwise the original. */
export async function downloadLink(
  deps: Pick<DownloadDeps, "signUrl" | "fast">,
  path: string,
  sizeBytes: number | undefined,
  headers: Headers,
): Promise<string | null> {
  if (deps.fast && sizeBytes) {
    if (headers.get(BACKUP_HEADER) === "backup") deps.fast.distrust(path);
    else {
      const url = await deps.fast.link(path, sizeBytes, DOWNLOAD_REDIRECT_TTL_SECONDS);
      if (url) return url;
    }
  }
  return deps.signUrl(path, DOWNLOAD_REDIRECT_TTL_SECONDS);
}

/** Real dependencies over a service-role Supabase client. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function supabaseDownloadDeps(supabase: any): DownloadDeps {
  return {
    async findPaper(packId, version) {
      const [{ data, error }, hidden] = await Promise.all([
        supabase
          .from("published_papers")
          .select("size_bytes")
          .eq("pack_id", packId)
          .eq("pack_version", version)
          .maybeSingle(),
        hiddenContent(supabase),
      ]);
      if (error || !hidden) return { found: false, error: true };
      return data && !hidden.has(packId) ? { found: true, sizeBytes: data.size_bytes } : { found: false };
    },
    async recordDownload({ packId, version, clientHash, installHash }) {
      const { data, error } = await supabase.rpc("record_paper_download", {
        p_pack_id: packId,
        p_pack_version: version,
        p_client_hash: clientHash,
        p_install_hash: installHash,
        p_network_hour_limit: DOWNLOAD_LIMITS.perNetworkPerHour,
        p_install_hour_limit: DOWNLOAD_LIMITS.perInstallPerHour,
        p_install_day_limit: DOWNLOAD_LIMITS.perInstallPerDay,
      });
      if (error || !data) return { error: true };
      const row = Array.isArray(data) ? data[0] : data;
      if (!row || typeof row.allowed !== "boolean") return { error: true };
      return { allowed: row.allowed, reason: row.reason ?? null };
    },
    async signUrl(storagePath, ttlSeconds) {
      const { data, error } = await supabase.storage
        .from(PUBLISHED_PAPERS_BUCKET)
        .createSignedUrl(storagePath, ttlSeconds);
      return error || !data?.signedUrl ? null : data.signedUrl;
    },
    warn(message) {
      console.warn(message);
    },
    access: supabaseAccessDeps(supabase),
  };
}

/** The original file, for copying it to R2. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function supabaseOriginal(supabase: any) {
  return async (path: string): Promise<Uint8Array | null> => {
    const { data, error } = await supabase.storage.from(PUBLISHED_PAPERS_BUCKET).download(path);
    return error || !data ? null : new Uint8Array(await data.arrayBuffer());
  };
}
