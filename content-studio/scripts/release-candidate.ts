/**
 * Build a release candidate from a pinned commit of a local clone of the
 * content repository (docs/content-pipeline.md, "Release candidates").
 *
 *   node --experimental-strip-types scripts/release-candidate.ts \
 *     --source <path to the clone> --commit <sha or ref> --out <empty dir> \
 *     [--repository owner/name] [--paper 2016/physics ...] [--compare <dir of published ZIPs>]
 *
 * Reads committed content only (git cat-file), never the working tree.
 * Writes, into --out: packs/*.zip, release-manifest.json and report.md.
 * Publishes nothing and contacts nothing: no Supabase, no network.
 */
process.env.TZ = "UTC"; // ZIP timestamps are local time; fix them for reproducible bytes.

import { execFileSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { LocalGitProvider } from "../lib/content-source/local-git-provider.ts";
import { loadSnapshot } from "../lib/content-source/snapshot.ts";
import { describeSourceError } from "../lib/content-source/errors.ts";
import { CONTENT_PACK_FILENAME } from "../lib/export-pack.ts";
import { packContentFingerprint, readPackZip } from "../lib/pack-versioning.ts";
import { buildReleasePaper, packImageIds, releaseManifest, releaseReport, type PublishedPack, type ReleasePaper } from "../lib/content-pipeline/release-candidate.ts";

const STUDIO = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const APP_ROOT = resolve(STUDIO, "..");
const VALIDATOR = join(APP_ROOT, "tools/content_pipeline/validate_pack.py");

function args(argv: string[]) {
  const out: { source?: string; commit?: string; out?: string; repository: string; papers: string[]; compare?: string } = { repository: "content-repository", papers: [] };
  for (let i = 0; i < argv.length; i++) {
    const value = argv[i + 1];
    switch (argv[i]) {
      case "--source": out.source = value; i++; break;
      case "--commit": out.commit = value; i++; break;
      case "--out": out.out = value; i++; break;
      case "--repository": out.repository = value; i++; break;
      case "--paper": out.papers.push(value); i++; break;
      case "--compare": out.compare = value; i++; break;
      default: throw new Error(`Unknown argument ${argv[i]}`);
    }
  }
  if (!out.source || !out.commit || !out.out) throw new Error("Usage: --source <clone> --commit <sha|ref> --out <dir> [--repository owner/name] [--paper key ...] [--compare dir]");
  return out as Required<Pick<typeof out, "source" | "commit" | "out">> & typeof out;
}

function git(root: string, ...a: string[]): string {
  return execFileSync("git", ["-C", root, ...a], { encoding: "utf8", env: { PATH: process.env.PATH, LANG: "C" } as unknown as NodeJS.ProcessEnv }).trim();
}

async function publishedPacks(dir: string): Promise<Map<string, PublishedPack>> {
  const out = new Map<string, PublishedPack>();
  for (const name of readdirSync(dir).filter((f) => f.endsWith(".zip")).sort()) {
    const pack = await readPackZip(readFileSync(join(dir, name)), CONTENT_PACK_FILENAME);
    const id = String(pack.pack_id);
    const version = String(pack.pack_version);
    const prev = out.get(id);
    // Keep the newest version of each pack.
    if (!prev || version.localeCompare(prev.pack_version, undefined, { numeric: true }) > 0) {
      out.set(id, { pack_version: version, fingerprint: packContentFingerprint(pack), image_ids: packImageIds(pack) });
    }
  }
  return out;
}

async function main() {
  const a = args(process.argv.slice(2));
  const outDir = resolve(a.out);
  if (existsSync(outDir) && readdirSync(outDir).length > 0) throw new Error(`${outDir} is not empty`);
  mkdirSync(join(outDir, "packs"), { recursive: true });

  const provider = new LocalGitProvider({ root: resolve(a.source) });
  const snapshot = await loadSnapshot(provider, a.repository, a.commit);
  const generatedAt = new Date(git(resolve(a.source), "show", "-s", "--format=%cI", snapshot.commitSha)).toISOString();
  const published = a.compare ? await publishedPacks(resolve(a.compare)) : undefined;

  const keys = a.papers.length ? a.papers : snapshot.papers.map((p) => p.paper_key);
  const taken = new Set<string>();
  // Papers that are live keep their pack IDs first, so a colliding paper is the one skipped.
  const ordered = [...keys].sort((x, y) => {
    const px = snapshot.papers.find((p) => p.paper_key === x)?.published ? 0 : 1;
    const py = snapshot.papers.find((p) => p.paper_key === y)?.published ? 0 : 1;
    return px - py || x.localeCompare(y);
  });
  const results = new Map<string, ReleasePaper>();
  const scratch = mkdtempSync(join(tmpdir(), "euee-rc-"));
  const jsonFiles: string[] = [];
  try {
    for (const key of ordered) {
      const built = await buildReleasePaper(snapshot, key, { generatedAt, published, takenPackIds: taken });
      results.set(key, built.result);
      if (built.zipBytes && built.pack && built.result.zip) {
        writeFileSync(join(outDir, "packs", built.result.zip.file), built.zipBytes);
        const json = join(scratch, `${built.result.pack_id}.json`);
        writeFileSync(json, JSON.stringify(built.pack));
        jsonFiles.push(json);
      }
    }
    let passed: boolean | null = null;
    if (jsonFiles.length) {
      try {
        // The repository's own validator; it imports its sibling pack_checksum.py.
        execFileSync("python3", [VALIDATOR, ...jsonFiles], { stdio: ["ignore", "pipe", "pipe"], cwd: scratch });
        passed = true;
      } catch (error) {
        passed = false;
        const e = error as { stdout?: Buffer; stderr?: Buffer };
        const output = `${e.stdout?.toString("utf8") ?? ""}\n${e.stderr?.toString("utf8") ?? ""}`;
        process.stderr.write(output.split("\n").filter((l) => l && !l.endsWith(": OK")).join("\n").replaceAll(scratch, "") + "\n");
      }
    }
    let appCommit: string | null = null;
    let clean: boolean | null = null;
    try {
      appCommit = git(APP_ROOT, "rev-parse", "HEAD");
      clean = git(APP_ROOT, "status", "--porcelain", "--", "content-studio/lib", "content-studio/scripts").length === 0;
    } catch { /* not a git checkout */ }

    const papers = keys.map((k) => results.get(k)!);
    const manifest = releaseManifest(snapshot, generatedAt, papers, { app_commit: appCommit, app_tree_clean: clean, exporter: "content-studio/lib/export-pack.ts" }, passed);
    writeFileSync(join(outDir, "release-manifest.json"), JSON.stringify(manifest, null, 2) + "\n");
    writeFileSync(join(outDir, "report.md"), releaseReport(manifest));
    console.log(`Built ${manifest.totals.built} of ${manifest.totals.papers} papers (${manifest.totals.questions_built} questions); skipped ${manifest.totals.skipped}.`);
    console.log(`Pack validation: ${passed === null ? "not run" : passed ? "passed" : "FAILED"}. Distribution eligible: ${manifest.distribution_eligible ? "yes" : "no"}.`);
    console.log(`Wrote ${outDir}`);
    if (passed === false) process.exitCode = 1;
  } finally {
    rmSync(scratch, { recursive: true, force: true });
  }
}

main().catch((error) => {
  console.error(error instanceof Error && "kind" in error ? describeSourceError(error) : error instanceof Error ? error.message : String(error));
  process.exitCode = 1;
});
