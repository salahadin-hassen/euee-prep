/**
 * The private content repository on GitHub, read through the REST API at a
 * pinned commit. Server side only: the credential comes from a TokenSource
 * that reads server environment variables, and it is sent only to
 * api.github.com in the Authorization header. It never appears in an error,
 * a log line or a response to the browser.
 *
 * Failures map to ContentSourceError kinds. Timeouts, network errors and 5xx
 * are retried with backoff (default 3 attempts in all); a rate limit is
 * retried once only when GitHub says it resets within a few seconds.
 */
import { ContentSourceError, redact } from "./errors.ts";
import {
  MAX_SOURCE_FILE_BYTES,
  assertCommitSha,
  assertRef,
  assertRepoPath,
  type ContentSourceProvider,
} from "./provider.ts";

export type TokenSource = () => Promise<string>;

export interface GitHubProviderOptions {
  owner: string;
  repo: string;
  token: TokenSource;
  fetch?: typeof fetch;
  baseUrl?: string;
  timeoutMs?: number;
  maxAttempts?: number;
  /** Injectable for tests. */
  sleep?: (ms: number) => Promise<void>;
  now?: () => number;
}

const NAME = /^[A-Za-z0-9_.-]{1,100}$/;
const API_VERSION = "2022-11-28";

export function parseRepository(value: string): { owner: string; repo: string } {
  const [owner, repo, extra] = (value ?? "").split("/");
  if (!owner || !repo || extra !== undefined || !NAME.test(owner) || !NAME.test(repo)) {
    throw new ContentSourceError("not_configured", "The content repository must be given as owner/name.");
  }
  return { owner, repo };
}

export class GitHubProvider implements ContentSourceProvider {
  readonly description: string;
  private readonly owner: string;
  private readonly repo: string;
  private readonly token: TokenSource;
  private readonly fetchImpl: typeof fetch;
  private readonly baseUrl: string;
  private readonly timeoutMs: number;
  private readonly maxAttempts: number;
  private readonly sleep: (ms: number) => Promise<void>;
  private readonly now: () => number;

  constructor(options: GitHubProviderOptions) {
    if (!NAME.test(options.owner) || !NAME.test(options.repo)) {
      throw new ContentSourceError("not_configured", "The content repository must be given as owner/name.");
    }
    this.owner = options.owner;
    this.repo = options.repo;
    this.token = options.token;
    this.fetchImpl = options.fetch ?? fetch;
    this.baseUrl = (options.baseUrl ?? "https://api.github.com").replace(/\/$/, "");
    this.timeoutMs = options.timeoutMs ?? 10_000;
    this.maxAttempts = Math.max(1, Math.min(options.maxAttempts ?? 3, 5));
    this.sleep = options.sleep ?? ((ms) => new Promise((r) => setTimeout(r, ms)));
    this.now = options.now ?? Date.now;
    this.description = `GitHub ${this.owner}/${this.repo}`;
  }

  async resolveCommit(ref: string): Promise<string> {
    assertRef(ref);
    const bytes = await this.get(`/repos/${this.owner}/${this.repo}/commits/${encodeURIComponent(ref)}`, "application/vnd.github.sha", 256);
    const sha = new TextDecoder().decode(bytes).trim();
    if (!/^[0-9a-f]{40}$/.test(sha)) throw new ContentSourceError("invalid_response", "GitHub returned an unexpected commit id.");
    return sha;
  }

  async readFile(commitSha: string, path: string): Promise<Uint8Array> {
    assertCommitSha(commitSha);
    assertRepoPath(path);
    const encodedPath = path.split("/").map(encodeURIComponent).join("/");
    return this.get(
      `/repos/${this.owner}/${this.repo}/contents/${encodedPath}?ref=${commitSha}`,
      "application/vnd.github.raw+json",
      MAX_SOURCE_FILE_BYTES,
    );
  }

  private async get(path: string, accept: string, maxBytes: number): Promise<Uint8Array> {
    let lastError: ContentSourceError | null = null;
    for (let attempt = 1; attempt <= this.maxAttempts; attempt++) {
      try {
        return await this.once(path, accept, maxBytes);
      } catch (e) {
        const error = e instanceof ContentSourceError ? e : new ContentSourceError("unavailable", "GitHub could not be reached.");
        lastError = error;
        const shortRateLimit = error.kind === "rate_limited" && error.retryAfterSeconds !== null && error.retryAfterSeconds <= 5 && attempt === 1;
        if (attempt === this.maxAttempts || !(error.retryable || shortRateLimit)) throw error;
        await this.sleep(shortRateLimit ? (error.retryAfterSeconds ?? 1) * 1000 : 250 * 2 ** (attempt - 1));
      }
    }
    throw lastError ?? new ContentSourceError("unavailable", "GitHub could not be reached.");
  }

  private async once(path: string, accept: string, maxBytes: number): Promise<Uint8Array> {
    let token: string;
    try {
      token = await this.token();
    } catch (e) {
      if (e instanceof ContentSourceError) throw e;
      throw new ContentSourceError("unauthorized", "Could not obtain a credential for the content repository.");
    }
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), this.timeoutMs);
    let response: Response;
    try {
      response = await this.fetchImpl(`${this.baseUrl}${path}`, {
        method: "GET",
        headers: {
          Accept: accept,
          Authorization: `Bearer ${token}`,
          "X-GitHub-Api-Version": API_VERSION,
          "User-Agent": "euee-content-studio",
        },
        redirect: "error",
        signal: controller.signal,
        cache: "no-store",
      });
    } catch (e) {
      clearTimeout(timer);
      if (controller.signal.aborted) throw new ContentSourceError("timeout", "GitHub did not answer in time.");
      throw new ContentSourceError("unavailable", redact(`GitHub could not be reached (${(e as Error)?.name ?? "error"}).`, [token]));
    }
    try {
      if (!response.ok) throw this.statusError(response);
      const declared = Number(response.headers.get("content-length") ?? "0");
      if (declared > maxBytes) throw new ContentSourceError("invalid_response", "A file in the content repository is too large.");
      const bytes = new Uint8Array(await response.arrayBuffer());
      if (bytes.byteLength > maxBytes) throw new ContentSourceError("invalid_response", "A file in the content repository is too large.");
      return bytes;
    } catch (e) {
      if (controller.signal.aborted) throw new ContentSourceError("timeout", "GitHub did not answer in time.");
      throw e;
    } finally {
      clearTimeout(timer);
    }
  }

  /** Maps a non-2xx answer to an error. The response body is never read or shown. */
  private statusError(response: Response): ContentSourceError {
    const status = response.status;
    const remaining = response.headers.get("x-ratelimit-remaining");
    const retryAfter = Number(response.headers.get("retry-after") ?? "");
    const reset = Number(response.headers.get("x-ratelimit-reset") ?? "");
    const waitSeconds = Number.isFinite(retryAfter) && retryAfter > 0
      ? retryAfter
      : Number.isFinite(reset) && reset > 0 ? Math.max(0, Math.ceil(reset - this.now() / 1000)) : null;
    if (status === 429 || (status === 403 && (remaining === "0" || response.headers.has("retry-after")))) {
      return new ContentSourceError("rate_limited", "GitHub's rate limit was reached. Try again later.", waitSeconds);
    }
    if (status === 401) return new ContentSourceError("unauthorized", "GitHub refused the content repository credential.");
    if (status === 403) return new ContentSourceError("forbidden", "The credential may not read the content repository.");
    if (status === 404) {
      return new ContentSourceError("not_found", "Not found in the content repository, or the credential cannot see it.");
    }
    if (status === 422) return new ContentSourceError("not_found", "No such branch, tag or commit.");
    if (status >= 500) return new ContentSourceError("unavailable", `GitHub is unavailable (HTTP ${status}).`);
    return new ContentSourceError("invalid_response", `GitHub answered HTTP ${status}.`);
  }
}

/** A fixed token, e.g. a fine-grained personal access token with Contents: read. */
export function staticTokenSource(token: string): TokenSource {
  if (!token || token.length < 20) {
    throw new ContentSourceError("not_configured", "The content repository token is missing.");
  }
  return async () => token;
}
