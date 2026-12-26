/**
 * The content source adapter: providers (in-memory, local git),
 * manifest and hash verification, failure handling and credential hygiene.
 */
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { after, before, describe, it } from "node:test";
import { ContentSourceError, describeSourceError, redact } from "../lib/content-source/errors.ts";
import { MemoryProvider } from "../lib/content-source/memory-provider.ts";
import { LocalGitProvider } from "../lib/content-source/local-git-provider.ts";
import { loadSnapshot, parseManifest } from "../lib/content-source/snapshot.ts";
import { loadSourcePaper } from "../lib/content-source/paper.ts";
import { COMMIT_1, REPOSITORY, buildRepo, png, question } from "./fixtures/content-repo.ts";

const TOKEN = "ghs_" + "T0k3n".repeat(8);

async function rejectsKind(promise: Promise<unknown>, kind: string) {
  await assert.rejects(promise, (e: unknown) => e instanceof ContentSourceError && e.kind === kind);
}

describe("snapshot and manifest verification", () => {
  it("loads the catalog, provenance and a paper at a pinned commit", async () => {
    const p = new MemoryProvider();
    p.addCommit(COMMIT_1, buildRepo(), ["main"]);
    const snap = await loadSnapshot(p, REPOSITORY, "main");
    assert.equal(snap.commitSha, COMMIT_1);
    assert.equal(snap.papers.length, 1);
    const paper = await loadSourcePaper(snap, "2016/physics");
    assert.deepEqual(paper.questions.map((q) => q.sourceKey), ["2016/physics#1", "2016/physics#2", "2016/physics#3"]);
    assert.equal(paper.questions[1].figure?.path, "papers/2016/physics/q02.png");
    assert.equal(paper.questions[0].figure, null);
    assert.match(paper.questionFile.sha256, /^[0-9a-f]{64}$/);
  });

  it("a full SHA is used as given, without resolving a ref", async () => {
    const p = new MemoryProvider();
    p.addCommit(COMMIT_1, buildRepo());
    await loadSnapshot(p, REPOSITORY, COMMIT_1);
    assert.ok(!p.calls.some((c) => c.startsWith("resolve:")));
  });

  it("refuses a file whose bytes differ from the manifest", async () => {
    const files = buildRepo();
    files["papers/2016/physics/physics-2016.json"] = new TextEncoder().encode('{"questions":[]}');
    const p = new MemoryProvider();
    p.addCommit(COMMIT_1, files);
    const snap = await loadSnapshot(p, REPOSITORY, COMMIT_1);
    await rejectsKind(loadSourcePaper(snap, "2016/physics"), "integrity");
  });

  it("refuses a substituted figure", async () => {
    const files = buildRepo();
    files["papers/2016/physics/q02.png"] = png(99);
    const p = new MemoryProvider();
    p.addCommit(COMMIT_1, files);
    await rejectsKind(loadSourcePaper(await loadSnapshot(p, REPOSITORY, COMMIT_1), "2016/physics"), "integrity");
  });

  it("refuses to read a file the manifest does not list", async () => {
    const files = { ...buildRepo(), "papers/2016/scan.pdf": new TextEncoder().encode("not listed") };
    const p = new MemoryProvider();
    p.addCommit(COMMIT_1, files);
    const snap = await loadSnapshot(p, REPOSITORY, COMMIT_1);
    await rejectsKind(snap.readVerified("papers/2016/scan.pdf"), "integrity");
  });

  it("refuses a malformed or inconsistent manifest", () => {
    const bad = (doc: unknown) => () => parseManifest(new TextEncoder().encode(JSON.stringify(doc)));
    assert.throws(bad({ files: [] }), /no file list/);
    assert.throws(bad({ files: [{ path: "a.json", sha256: "xyz", size_bytes: 1 }] }), /malformed/);
    assert.throws(bad({ files: [{ path: "../a.json", sha256: "a".repeat(64), size_bytes: 1 }] }), /invalid path/);
    assert.throws(bad({ file_count: 2, files: [{ path: "a.json", sha256: "a".repeat(64), size_bytes: 1 }] }), /file_count/);
    assert.throws(bad({ files: [{ path: "a.json", sha256: "a".repeat(64), size_bytes: 1 }, { path: "a.json", sha256: "a".repeat(64), size_bytes: 1 }] }), /twice/);
    assert.throws(() => parseManifest(new TextEncoder().encode("{not json")), /not valid UTF-8 JSON/);
  });

  it("a missing paper or bad paper key is a clear error", async () => {
    const p = new MemoryProvider();
    p.addCommit(COMMIT_1, buildRepo());
    const snap = await loadSnapshot(p, REPOSITORY, COMMIT_1);
    await rejectsKind(loadSourcePaper(snap, "2017/physics"), "not_found");
    await rejectsKind(loadSourcePaper(snap, "../2016/physics"), "invalid_request");
  });

  it("a provider outage, refusal or rate limit surfaces as its own kind", async () => {
    for (const kind of ["unavailable", "unauthorized", "rate_limited", "timeout"] as const) {
      const p = new MemoryProvider();
      p.addCommit(COMMIT_1, buildRepo());
      p.fail = kind;
      await rejectsKind(loadSnapshot(p, REPOSITORY, COMMIT_1), kind);
    }
  });

  it("the content version changes when any question value changes", async () => {
    const load = async (files: Record<string, Uint8Array>) => {
      const p = new MemoryProvider();
      p.addCommit(COMMIT_1, files);
      return (await loadSourcePaper(await loadSnapshot(p, REPOSITORY, COMMIT_1), "2016/physics")).contentSha256;
    };
    const a = await load(buildRepo());
    assert.equal(await load(buildRepo()), a, "same content, same version");
    assert.notEqual(await load(buildRepo({ questions: [question(1), question(2, { prompt: "Placeholder question two refers to the figure?", explanation: "Changed." }), question(3)] })), a);
    assert.notEqual(await load(buildRepo({ figures: { "q02.png": png(7) } })), a);
  });
});

describe("local git provider", () => {
  let root: string;
  let sha: string;
  before(() => {
    root = mkdtempSync(join(tmpdir(), "content-repo-test-"));
    const git = (...args: string[]) => execFileSync("git", ["-C", root, "-c", "user.name=t", "-c", "user.email=t@example.invalid", ...args], { stdio: "pipe" }).toString().trim();
    git("init", "-q", "-b", "main");
    for (const [path, bytes] of Object.entries(buildRepo())) {
      mkdirSync(dirname(join(root, path)), { recursive: true });
      writeFileSync(join(root, path), bytes);
    }
    git("add", "-A");
    git("commit", "-q", "-m", "fixture");
    sha = git("rev-parse", "HEAD");
    // Placed after the commit, like a scan dropped in for a local build.
    writeFileSync(join(root, "papers/2016/physics.pdf"), "%" + "PDF-1.4 untracked");
    writeFileSync(join(root, "catalog/papers.json"), "{\"papers\": []}");
  });
  after(() => rmSync(root, { recursive: true, force: true }));

  it("reads committed files at the pinned commit, not the working tree", async () => {
    const p = new LocalGitProvider({ root });
    assert.equal(await p.resolveCommit("main"), sha);
    const snap = await loadSnapshot(p, REPOSITORY, sha);
    assert.equal(snap.papers.length, 1, "the uncommitted edit to the catalog is not seen");
    await rejectsKind(p.readFile(sha, "papers/2016/physics.pdf"), "not_found");
  });

  it("refuses paths and refs that could escape or inject options", async () => {
    const p = new LocalGitProvider({ root });
    await rejectsKind(p.readFile(sha, "../etc/passwd"), "invalid_request");
    await rejectsKind(p.readFile(sha, "/etc/passwd"), "invalid_request");
    await rejectsKind(p.readFile("HEAD", "manifest.json"), "invalid_request");
    await rejectsKind(p.resolveCommit("--output=/tmp/x"), "invalid_request");
    await rejectsKind(p.resolveCommit("main..other"), "invalid_request");
    await rejectsKind(p.resolveCommit("no-such-branch"), "not_found");
  });

  it("a path that is not a clone is a configuration error", async () => {
    const p = new LocalGitProvider({ root: tmpdir() + "/definitely-not-a-repo-" + process.pid });
    await rejectsKind(p.resolveCommit("main"), "not_configured");
    assert.throws(() => new LocalGitProvider({ root: "relative/path" }), /absolute path/);
  });
});

describe("redaction", () => {
  it("removes known secrets and token-shaped strings", () => {
    const jwt = "eyJhbGciOiJSUzI1NiJ9.eyJpc3MiOiI3In0.c2lnbmF0dXJlLXNpZ25hdHVyZQ";
    const text = redact(`token=${TOKEN} Authorization: Bearer abcdefghijkl ${jwt} github_pat_${"x".repeat(30)} secret123456`, ["secret123456"]);
    assert.ok(!text.includes(TOKEN) && !text.includes(jwt) && !text.includes("secret123456") && !text.includes("abcdefghijkl"));
    assert.equal(describeSourceError(new Error(TOKEN)), "The content source failed unexpectedly.");
  });
});
