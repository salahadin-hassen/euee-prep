/**
 * Controlled paper downloads (lib/paper-download.ts): the handler that the
 * route runs, with the database and Storage replaced by recording fakes.
 */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import {
  DOWNLOAD_REDIRECT_TTL_SECONDS,
  catalogDownloadMode,
  clientIp,
  handlePaperDownload,
  installIdFrom,
  paperDownloadPath,
  parseDownloadParams,
  pseudonym,
  type DownloadDeps,
} from "../lib/paper-download.ts";

const PRODUCTION = { VERCEL_ENV: "production", PAPER_ACCESS_MODE: "open", DOWNLOAD_LOG_SECRET: "test-secret" };
const PREVIEW = { VERCEL_ENV: "preview", DOWNLOAD_LOG_SECRET: "test-secret" };
const PACK = "biology-2017-natural_science";

function fakeDeps(overrides: Partial<{
  found: boolean;
  findError: boolean;
  verdict: { allowed: boolean; reason: string | null } | { error: true };
  signed: string | null;
}> = {}) {
  const calls: string[] = [];
  const recorded: unknown[] = [];
  const warnings: string[] = [];
  const deps: DownloadDeps = {
    async findPaper(packId, version) {
      calls.push(`find:${packId}@${version}`);
      return { found: overrides.found ?? true, error: overrides.findError };
    },
    async recordDownload(args) {
      calls.push("record");
      recorded.push(args);
      return overrides.verdict ?? { allowed: true, reason: null };
    },
    async signUrl(path, ttl) {
      calls.push(`sign:${path}:${ttl}`);
      return overrides.signed === undefined ? `https://storage.example/${path}?token=t` : overrides.signed;
    },
    warn(message) {
      warnings.push(message);
    },
  };
  return { deps, calls, recorded, warnings };
}

const headers = (h: Record<string, string> = {}) =>
  new Headers({ "x-forwarded-for": "196.188.10.20, 10.0.0.1", ...h });

describe("catalog download mode", () => {
  it("keeps today's signed URLs unless explicitly switched", () => {
    assert.equal(catalogDownloadMode({}), "signed");
    assert.equal(catalogDownloadMode({ CATALOG_DOWNLOAD_MODE: "Controlled" }), "signed");
    assert.equal(catalogDownloadMode({ CATALOG_DOWNLOAD_MODE: "controlled" }), "controlled");
  });

  it("builds a stable per-paper link", () => {
    assert.equal(paperDownloadPath(PACK, "1.0.2"), `/api/papers/${PACK}/1.0.2/download`);
  });
});

describe("request parsing", () => {
  it("accepts real pack ids and versions only", () => {
    assert.deepEqual(parseDownloadParams(PACK, "1.0.0"), { packId: PACK, version: "1.0.0" });
    assert.equal(parseDownloadParams("../etc", "1.0.0"), null);
    assert.equal(parseDownloadParams(PACK, "latest"), null);
    assert.equal(parseDownloadParams(PACK, "1.0.0.zip"), null);
    assert.equal(parseDownloadParams("Biology", "1.0.0"), null);
  });

  it("takes the client IP from the first forwarded entry", () => {
    assert.equal(clientIp(headers()), "196.188.10.20");
    assert.equal(clientIp(new Headers({ "x-real-ip": "1.2.3.4" })), "1.2.3.4");
    assert.equal(clientIp(new Headers()), "unknown");
  });

  it("accepts only well-formed install ids", () => {
    assert.equal(installIdFrom(headers({ "x-install-id": "3f2b1c4d-aaaa-bbbb-cccc-123456789012" })),
      "3f2b1c4d-aaaa-bbbb-cccc-123456789012");
    assert.equal(installIdFrom(headers({ "x-install-id": "x" })), null);
    assert.equal(installIdFrom(headers({ "x-install-id": "a b c d e f g h" })), null);
    assert.equal(installIdFrom(headers()), null);
  });
});

describe("pseudonyms", () => {
  it("never contain the IP and are stable for one secret", () => {
    const a = pseudonym("ip", "196.188.10.20", PRODUCTION);
    assert.equal(a, pseudonym("ip", "196.188.10.20", PRODUCTION));
    assert.ok(!a.includes("196"));
    assert.match(a, /^[0-9a-f]{32}$/);
  });

  it("differ between secrets and between kinds", () => {
    assert.notEqual(pseudonym("ip", "x", PRODUCTION), pseudonym("ip", "x", { DOWNLOAD_LOG_SECRET: "other" }));
    assert.notEqual(pseudonym("ip", "x", PRODUCTION), pseudonym("install", "x", PRODUCTION));
  });

  it("refuse to hash without a secret", () => {
    assert.throws(() => pseudonym("ip", "1.2.3.4", {}), /DOWNLOAD_LOG_SECRET/);
  });
});

describe("handlePaperDownload", () => {
  it("redirects to a 60-second signed URL and logs pseudonyms only", async () => {
    const f = fakeDeps();
    const r = await handlePaperDownload(PACK, "1.0.0",
      headers({ "x-install-id": "3f2b1c4d-aaaa-bbbb-cccc-123456789012" }), f.deps, PRODUCTION);
    assert.equal(r.status, 302);
    assert.equal(r.headers.Location, `https://storage.example/${PACK}/1.0.0.zip?token=t`);
    assert.equal(r.headers["Cache-Control"], "no-store");
    assert.deepEqual(f.calls, [`find:${PACK}@1.0.0`, "record", `sign:${PACK}/1.0.0.zip:${DOWNLOAD_REDIRECT_TTL_SECONDS}`]);
    const logged = JSON.stringify(f.recorded);
    assert.ok(!logged.includes("196.188"), "raw IP must not reach the log");
    assert.ok(!logged.includes("3f2b1c4d"), "raw install id must not reach the log");
    assert.equal(DOWNLOAD_REDIRECT_TTL_SECONDS, 60);
  });

  it("works for old apps that send no install id", async () => {
    const f = fakeDeps();
    const r = await handlePaperDownload(PACK, "1.0.0", headers(), f.deps, PRODUCTION);
    assert.equal(r.status, 302);
    assert.equal((f.recorded[0] as { installHash: unknown }).installHash, null);
  });

  it("refuses on preview deployments before touching data", async () => {
    const f = fakeDeps();
    const r = await handlePaperDownload(PACK, "1.0.0", headers(), f.deps, PREVIEW);
    assert.equal(r.status, 403);
    assert.equal(r.headers["X-Studio-Read-Only"], "1");
    assert.deepEqual(f.calls, []);
  });

  it("rejects bad parameters without a lookup", async () => {
    const f = fakeDeps();
    const r = await handlePaperDownload("../x", "1.0.0", headers(), f.deps, PRODUCTION);
    assert.equal(r.status, 400);
    assert.deepEqual(f.calls, []);
  });

  it("answers 404 for unknown papers and does not log them", async () => {
    const f = fakeDeps({ found: false });
    const r = await handlePaperDownload(PACK, "9.9.9", headers(), f.deps, PRODUCTION);
    assert.equal(r.status, 404);
    assert.deepEqual(f.calls, [`find:${PACK}@9.9.9`]);
  });

  it("answers 429 with Retry-After when over a limit, without signing", async () => {
    const f = fakeDeps({ verdict: { allowed: false, reason: "network_hour" } });
    const r = await handlePaperDownload(PACK, "1.0.0", headers(), f.deps, PRODUCTION);
    assert.equal(r.status, 429);
    assert.equal(r.headers["Retry-After"], "600");
    assert.ok(!f.calls.some((c) => c.startsWith("sign:")));
  });

  it("uses a longer Retry-After for the daily limit", async () => {
    const f = fakeDeps({ verdict: { allowed: false, reason: "install_day" } });
    const r = await handlePaperDownload(PACK, "1.0.0", headers(), f.deps, PRODUCTION);
    assert.equal(r.headers["Retry-After"], "3600");
  });

  it("still serves the paper when the limiter is down, and says so in the logs", async () => {
    const f = fakeDeps({ verdict: { error: true } });
    const r = await handlePaperDownload(PACK, "1.0.0", headers(), f.deps, PRODUCTION);
    assert.equal(r.status, 302);
    assert.equal(f.warnings.length, 1);
    assert.match(f.warnings[0], /unlogged/);
  });

  it("fails cleanly when the catalog or Storage is unavailable", async () => {
    assert.equal((await handlePaperDownload(PACK, "1.0.0", headers(), fakeDeps({ findError: true }).deps, PRODUCTION)).status, 502);
    assert.equal((await handlePaperDownload(PACK, "1.0.0", headers(), fakeDeps({ signed: null }).deps, PRODUCTION)).status, 502);
  });
});
