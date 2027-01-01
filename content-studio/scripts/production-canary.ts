/**
 * Read-only production check (docs/production-hardening.md, OPS-2). Run daily
 * by .github/workflows/production-canary.yml; GitHub emails the repository
 * owner when it fails. Needs no credentials and changes nothing.
 *
 *   node --experimental-strip-types scripts/production-canary.ts https://<studio host>
 *
 * Fails when the catalog is unreachable, slow, malformed or smaller than
 * expected, when a paper does not say whether it is free or
 * paid, or when a freely downloadable pack is missing or the wrong size.
 * Prints pack ids and sizes only: no question content, no signed URLs.
 */
const EXPECTED_MINIMUM_PAPERS = Number(process.env.EXPECTED_MINIMUM_PAPERS ?? 52);
const TIMEOUT_MS = 20_000;

interface CatalogPaper { pack_id?: unknown; pack_version?: unknown; size_bytes?: unknown; download_url?: unknown; access?: unknown }

let activeFetch: typeof fetch = fetch;

/** The whole answer: the time limit covers the body too, not only the first byte. */
async function get(url: string): Promise<{ status: number; headers: Headers; body: Uint8Array }> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);
  try {
    const res = await activeFetch(url, { signal: controller.signal, redirect: "follow", headers: { "user-agent": "euee-prep-canary" } });
    return { status: res.status, headers: res.headers, body: new Uint8Array(await res.arrayBuffer()) };
  } finally {
    clearTimeout(timer);
  }
}

export async function checkProduction(base: string, fetchImpl: typeof fetch = fetch): Promise<string[]> {
  activeFetch = fetchImpl;
  const failures: string[] = [];
  const started = Date.now();
  let res: Awaited<ReturnType<typeof get>>;
  try {
    res = await get(new URL("/api/published-papers", base).toString());
  } catch (e) {
    return [`catalog unreachable: ${(e as Error).name}`];
  }
  const ms = Date.now() - started;
  if (res.status !== 200) return [`catalog answered HTTP ${res.status}`];
  if (ms > 10_000) failures.push(`catalog took ${ms} ms`);
  if (!res.headers.get("strict-transport-security")) failures.push("catalog response has no Strict-Transport-Security header");
  let papers: CatalogPaper[];
  try {
    papers = (JSON.parse(new TextDecoder().decode(res.body)) as { papers?: CatalogPaper[] }).papers ?? [];
  } catch {
    return [...failures, "catalog is not JSON"];
  }
  if (papers.length < EXPECTED_MINIMUM_PAPERS) failures.push(`catalog lists ${papers.length} papers, expected at least ${EXPECTED_MINIMUM_PAPERS}`);
  const bad = papers.filter((p) => typeof p.pack_id !== "string" || typeof p.pack_version !== "string" || typeof p.size_bytes !== "number");
  if (bad.length) failures.push(`${bad.length} catalog entries lack pack_id, pack_version or size_bytes`);

  // Tiered catalog: an unlisted paper counts as paid, so a catalog with tiers
  // but no free paper means every paper is locked (the trial list is missing).
  const tiered = papers.filter((p) => p.access !== undefined);
  // Without tiers the server gives every paper away, paid ones included.
  if (tiered.length < papers.length) {
    failures.push(`${papers.length - tiered.length} papers are not marked free or paid: check PAPER_ACCESS_MODE at once, paid papers may be open to everyone`);
  }
  if (tiered.length > 0 && !tiered.some((p) => p.access === "trial")) {
    failures.push(`paid access is on but none of ${tiered.length} papers is free: apply the trial list`);
  }

  // One pack anyone may download (paid ones answer 401 without an account), chosen by the day so every pack is tried over time.
  const downloadable = papers.filter((p) => p.access !== "paid" && typeof p.download_url === "string" && typeof p.size_bytes === "number");
  if (downloadable.length === 0 && papers.length > 0) failures.push("no paper can be downloaded without an account, so no pack was tried");
  if (downloadable.length > 0) {
    const day = Math.floor(Date.now() / 86_400_000);
    const p = downloadable[day % downloadable.length];
    try {
      const pack = await get(p.download_url as string);
      const bytes = pack.body.byteLength;
      if (pack.status !== 200) failures.push(`pack ${String(p.pack_id)} answered HTTP ${pack.status}`);
      else if (bytes !== p.size_bytes) failures.push(`pack ${String(p.pack_id)} is ${bytes} bytes, catalog says ${String(p.size_bytes)}`);
      else console.log(`pack ${String(p.pack_id)} ${String(p.pack_version)}: ${bytes} bytes, as listed`);
    } catch (e) {
      failures.push(`pack ${String(p.pack_id)} unreachable: ${(e as Error).name}`);
    }
  }
  console.log(`catalog: ${papers.length} papers in ${ms} ms; ${downloadable.length} with a direct download`);
  return failures;
}

if (process.argv[1]?.endsWith("production-canary.ts")) {
  const base = process.argv[2];
  if (!base) { console.error("usage: production-canary.ts <base url>"); process.exit(2); }
  const failures = await checkProduction(base);
  for (const f of failures) console.error(`FAIL ${f}`);
  console.log(failures.length ? `${failures.length} problem(s)` : "OK");
  process.exit(failures.length ? 1 : 0);
}
