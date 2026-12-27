/**
 * A copy of the published files on Cloudflare R2, which charges nothing for
 * downloads (docs/content-delivery-security.md, "Fast downloads").
 *
 * Supabase Storage stays the only original. Publishing writes there and never
 * waits for R2. A file is served from R2 only after R2 confirmed that it holds
 * it whole; otherwise the caller links to Supabase and the file is copied in
 * the background, so R2 fills and repairs itself. Unset the R2_ variables and
 * everything comes from Supabase, as before.
 */
import { createHash } from "node:crypto";
import { AwsClient } from "aws4fetch";

type Env = Record<string, string | undefined>;

/** A student waits for this check, so a slow R2 counts as an absent one. */
export const CHECK_TIMEOUT_MS = 800;
const COPY_TIMEOUT_MS = 20_000;
/** How long one confirmed file is trusted without asking again. */
const TRUST_MS = 10 * 60_000;
/** How long R2 is left alone after it failed. */
const PAUSE_MS = 60_000;

export interface FastStorage {
  /** A short link to the file, or null: use Supabase. Never throws. */
  link(path: string, sizeBytes: number, ttlSeconds: number): Promise<string | null>;
  /** The student's phone could not use the last link: check this file again. */
  distrust(path: string): void;
}

export interface FastStorageDeps {
  /** The original file from Supabase; null when it cannot be read. */
  original(path: string): Promise<Uint8Array | null>;
  /** Runs work after the answer has been sent. */
  later(work: () => Promise<void>): void;
  warn(message: string): void;
  fetch?: typeof fetch;
  now?: () => number;
}

/** What this server instance knows about R2, shared by its requests. */
export interface FastStorageMemory { trusted: Map<string, number>; copying: Set<string>; pausedUntil: number }
export const newMemory = (): FastStorageMemory => ({ trusted: new Map(), copying: new Set(), pausedUntil: 0 });
const sharedMemory = newMemory();

/** Null when R2 is not set up. */
export function fastStorage(deps: FastStorageDeps, env: Env = process.env, memory = sharedMemory): FastStorage | null {
  const { R2_ACCOUNT_ID: account, R2_BUCKET: bucket, R2_ACCESS_KEY_ID: accessKeyId, R2_SECRET_ACCESS_KEY: secretAccessKey } = env;
  if (!account || !bucket || !accessKeyId || !secretAccessKey) return null;
  if (!/^[a-f0-9]{32}$/.test(account) || !/^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$/.test(bucket)) {
    deps.warn("R2_ACCOUNT_ID or R2_BUCKET is not valid; files come from Supabase");
    return null;
  }
  const call = deps.fetch ?? fetch;
  const now = deps.now ?? Date.now;
  const aws = new AwsClient({ accessKeyId, secretAccessKey, service: "s3", region: "auto", retries: 0 });
  const urlOf = (path: string) => `https://${account}.r2.cloudflarestorage.com/${bucket}/${path.split("/").map(encodeURIComponent).join("/")}`;
  const pause = (why: string) => {
    memory.pausedUntil = now() + PAUSE_MS;
    deps.warn(`R2 ${why}; files come from Supabase for a minute`);
  };

  async function copy(path: string, sizeBytes: number) {
    if (memory.copying.has(path)) return;
    memory.copying.add(path);
    try {
      const bytes = await deps.original(path);
      // Half a file must never become the copy.
      if (!bytes || bytes.byteLength !== sizeBytes) return deps.warn(`not copied to R2, the original could not be read whole: ${path}`);
      // R2 compares the bytes with this hash and stores all of them or nothing.
      const request = await aws.sign(urlOf(path), {
        method: "PUT",
        body: bytes as BodyInit,
        headers: { "content-type": "application/zip", "x-amz-content-sha256": createHash("sha256").update(bytes).digest("hex") },
      });
      // The bytes themselves, not the request: a request streams its body without
      // saying how long it is, and R2 refuses that (411).
      const answer = await call(request.url, { method: "PUT", headers: request.headers, body: bytes as BodyInit, signal: AbortSignal.timeout(COPY_TIMEOUT_MS) });
      if (!answer.ok) deps.warn(`copy to R2 answered ${answer.status}: ${path}`);
    } catch (e) {
      deps.warn(`copy to R2 failed (${(e as Error).name}): ${path}`);
    } finally {
      memory.copying.delete(path);
    }
  }

  async function holds(path: string, sizeBytes: number): Promise<boolean> {
    if ((memory.trusted.get(path) ?? 0) > now()) return true;
    const request = await aws.sign(urlOf(path), { method: "HEAD" });
    const answer = await call(request.url, { method: "HEAD", headers: request.headers, signal: AbortSignal.timeout(CHECK_TIMEOUT_MS) });
    if (answer.ok && Number(answer.headers.get("content-length")) === sizeBytes) {
      memory.trusted.set(path, now() + TRUST_MS);
      return true;
    }
    if (answer.ok || answer.status === 404) deps.later(() => copy(path, sizeBytes));
    else pause(`answered ${answer.status}`);
    return false;
  }

  return {
    async link(path, sizeBytes, ttlSeconds) {
      if (memory.pausedUntil > now()) return null;
      try {
        if (!(await holds(path, sizeBytes))) return null;
        const url = new URL(urlOf(path));
        url.searchParams.set("X-Amz-Expires", String(ttlSeconds));
        return (await aws.sign(url.toString(), { method: "GET", aws: { signQuery: true } })).url;
      } catch (e) {
        pause(`did not answer (${(e as Error).name})`);
        return null;
      }
    },
    distrust(path) {
      memory.trusted.delete(path);
    },
  };
}
