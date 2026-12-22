/**
 * The content source adapter: providers (in-memory, local git, GitHub),
 * manifest and hash verification, failure handling and credential hygiene.
 * No network: GitHub is a stand-in fetch.
 */
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { generateKeyPairSync, createVerify } from "node:crypto";
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { after, before, describe, it } from "node:test";
import { ContentSourceError, describeSourceError, redact } from "../lib/content-source/errors.ts";
import { MemoryProvider } from "../lib/content-source/memory-provider.ts";
import { LocalGitProvider } from "../lib/content-source/local-git-provider.ts";
import { GitHubProvider, parseRepository, staticTokenSource } from "../lib/content-source/github-provider.ts";
import { gitHubAppTokenSource } from "../lib/content-source/github-app-token.ts";
import { configuredContentSource, contentSourceStatus } from "../lib/content-source/config.ts";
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

/** A stand-in for GitHub's REST API. `routes` answer by URL path prefix. */
function fakeGitHub(answer: (url: URL, init: RequestInit) => Response | Promise<Response>) {
  const requests: { url: URL; init: RequestInit }[] = [];
  const fetchImpl = (async (input: string | URL, init: RequestInit = {}) => {
    const url = new URL(String(input));
    requests.push({ url, init });
    return answer(url, init);
  }) as typeof fetch;
  return { fetchImpl, requests };
}

const noSleep = async () => {};

describe("GitHub provider", () => {
  it("reads a file at a commit with a bearer token and the API version, without following redirects", async () => {
    const gh = fakeGitHub(() => new Response("hello"));
    const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: gh.fetchImpl, sleep: noSleep });
    const bytes = await p.readFile(COMMIT_1, "papers/2016/physics/q02.png");
    assert.equal(new TextDecoder().decode(bytes), "hello");
    const { url, init } = gh.requests[0];
    assert.equal(url.pathname, "/repos/o/r/contents/papers/2016/physics/q02.png");
    assert.equal(url.searchParams.get("ref"), COMMIT_1);
    const headers = init.headers as Record<string, string>;
    assert.equal(headers.Authorization, `Bearer ${TOKEN}`);
    assert.equal(headers["X-GitHub-Api-Version"], "2022-11-28");
    assert.equal(init.redirect, "error");
  });

  it("resolves a branch to a full SHA", async () => {
    const gh = fakeGitHub(() => new Response(COMMIT_1));
    const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: gh.fetchImpl, sleep: noSleep });
    assert.equal(await p.resolveCommit("main"), COMMIT_1);
    assert.equal((gh.requests[0].init.headers as Record<string, string>).Accept, "application/vnd.github.sha");
  });

  const cases: [string, () => Response, string][] = [
    ["401", () => new Response("bad credentials " + TOKEN, { status: 401 }), "unauthorized"],
    ["403 without rate-limit headers", () => new Response("no", { status: 403 }), "forbidden"],
    ["403 rate limit", () => new Response("", { status: 403, headers: { "x-ratelimit-remaining": "0", "x-ratelimit-reset": String(Math.floor(Date.now() / 1000) + 600) } }), "rate_limited"],
    ["429", () => new Response("", { status: 429, headers: { "retry-after": "120" } }), "rate_limited"],
    ["404 (missing, or no access)", () => new Response("", { status: 404 }), "not_found"],
    ["500", () => new Response("", { status: 500 }), "unavailable"],
    ["302 redirect", () => new Response("", { status: 302 }), "invalid_response"],
  ];
  for (const [name, response, kind] of cases) {
    it(`maps ${name} to ${kind}, and never puts the token in the message`, async () => {
      const gh = fakeGitHub(response);
      const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: gh.fetchImpl, sleep: noSleep });
      await assert.rejects(p.readFile(COMMIT_1, "manifest.json"), (e: unknown) => {
        assert.ok(e instanceof ContentSourceError);
        assert.equal(e.kind, kind);
        assert.ok(!e.message.includes(TOKEN));
        assert.ok(!describeSourceError(e).includes(TOKEN));
        return true;
      });
    });
  }

  it("retries a 5xx and succeeds", async () => {
    let n = 0;
    const gh = fakeGitHub(() => (++n < 3 ? new Response("", { status: 502 }) : new Response("ok")));
    const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: gh.fetchImpl, sleep: noSleep });
    assert.equal(new TextDecoder().decode(await p.readFile(COMMIT_1, "manifest.json")), "ok");
    assert.equal(gh.requests.length, 3);
  });

  it("gives up after the attempt limit on a persistent outage", async () => {
    const gh = fakeGitHub(() => new Response("", { status: 503 }));
    const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: gh.fetchImpl, sleep: noSleep });
    await rejectsKind(p.readFile(COMMIT_1, "manifest.json"), "unavailable");
    assert.equal(gh.requests.length, 3);
  });

  it("does not retry an authentication failure or a long rate limit", async () => {
    for (const status of [401, 429]) {
      const gh = fakeGitHub(() => new Response("", { status, headers: status === 429 ? { "retry-after": "300" } : {} }));
      const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: gh.fetchImpl, sleep: noSleep });
      await assert.rejects(p.readFile(COMMIT_1, "manifest.json"));
      assert.equal(gh.requests.length, 1, `HTTP ${status} is not retried`);
    }
  });

  it("retries once after a short rate limit", async () => {
    let n = 0;
    const gh = fakeGitHub(() => (++n === 1 ? new Response("", { status: 429, headers: { "retry-after": "1" } }) : new Response("ok")));
    const waits: number[] = [];
    const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: gh.fetchImpl, sleep: async (ms) => { waits.push(ms); } });
    await p.readFile(COMMIT_1, "manifest.json");
    assert.deepEqual(waits, [1000]);
  });

  it("times out a request that never answers", async () => {
    const fetchImpl = ((_: string, init: RequestInit) => new Promise((_, reject) => {
      init.signal?.addEventListener("abort", () => reject(Object.assign(new Error("aborted"), { name: "AbortError" })));
    })) as unknown as typeof fetch;
    const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: fetchImpl, timeoutMs: 20, maxAttempts: 1, sleep: noSleep });
    await rejectsKind(p.readFile(COMMIT_1, "manifest.json"), "timeout");
  });

  it("a network error that mentions the token is redacted", async () => {
    const fetchImpl = (async () => { throw new TypeError(`connect failed for Bearer ${TOKEN}`); }) as typeof fetch;
    const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: fetchImpl, maxAttempts: 1, sleep: noSleep });
    await assert.rejects(p.readFile(COMMIT_1, "manifest.json"), (e: unknown) => {
      assert.ok(e instanceof ContentSourceError && e.kind === "unavailable");
      assert.ok(!e.message.includes(TOKEN));
      return true;
    });
  });

  it("refuses an oversized response", async () => {
    const gh = fakeGitHub(() => new Response("x", { headers: { "content-length": String(50 * 1024 * 1024) } }));
    const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: gh.fetchImpl, sleep: noSleep });
    await rejectsKind(p.readFile(COMMIT_1, "manifest.json"), "invalid_response");
  });

  it("validates its inputs before any request", async () => {
    const gh = fakeGitHub(() => new Response("x"));
    const p = new GitHubProvider({ owner: "o", repo: "r", token: staticTokenSource(TOKEN), fetch: gh.fetchImpl, sleep: noSleep });
    await rejectsKind(p.readFile("main", "manifest.json"), "invalid_request");
    await rejectsKind(p.readFile(COMMIT_1, "../secrets"), "invalid_request");
    await rejectsKind(p.resolveCommit("--upload-pack=x"), "invalid_request");
    assert.equal(gh.requests.length, 0);
    assert.throws(() => parseRepository("not-a-repo"), /owner\/name/);
    assert.throws(() => staticTokenSource(""), /missing/);
  });
});

describe("GitHub App installation tokens", () => {
  const { privateKey, publicKey } = generateKeyPairSync("rsa", { modulusLength: 2048 });
  const pem = privateKey.export({ type: "pkcs1", format: "pem" }).toString();

  const issue = (permissions: Record<string, string>, status = 201) => fakeGitHub(async (url, init) => {
    assert.equal(url.pathname, "/app/installations/42/access_tokens");
    const jwt = String((init.headers as Record<string, string>).Authorization).replace("Bearer ", "");
    const [h, p, sig] = jwt.split(".");
    const verify = createVerify("RSA-SHA256");
    verify.update(`${h}.${p}`);
    assert.ok(verify.verify(publicKey, Buffer.from(sig, "base64url")), "JWT is signed by the app key");
    const claims = JSON.parse(Buffer.from(p, "base64url").toString());
    assert.equal(claims.iss, "7");
    assert.ok(claims.exp - claims.iat <= 600);
    assert.deepEqual(JSON.parse(String(init.body)), { repositories: ["content"], permissions: { contents: "read" } });
    return new Response(JSON.stringify({ token: TOKEN, expires_at: new Date(Date.now() + 3600_000).toISOString(), permissions }), { status });
  });

  it("requests a read-only token for one repository and caches it", async () => {
    const gh = issue({ contents: "read", metadata: "read" });
    const source = gitHubAppTokenSource({ appId: "7", installationId: "42", privateKeyPem: pem.replace(/\n/g, "\\n"), repository: "content", fetch: gh.fetchImpl });
    assert.equal(await source(), TOKEN);
    assert.equal(await source(), TOKEN);
    assert.equal(gh.requests.length, 1, "cached until near expiry");
  });

  it("refuses a token that can do more than read", async () => {
    for (const permissions of [{ contents: "write" }, { contents: "read", issues: "write" }, { metadata: "read" }] as Record<string, string>[]) {
      const gh = issue(permissions);
      const source = gitHubAppTokenSource({ appId: "7", installationId: "42", privateKeyPem: pem, repository: "content", fetch: gh.fetchImpl });
      await rejectsKind(source(), "forbidden");
    }
  });

  it("an uninstalled app or a bad key is a clear error", async () => {
    const gh = fakeGitHub(() => new Response("", { status: 404 }));
    await rejectsKind(gitHubAppTokenSource({ appId: "7", installationId: "42", privateKeyPem: pem, repository: "content", fetch: gh.fetchImpl })(), "forbidden");
    assert.throws(() => gitHubAppTokenSource({ appId: "7", installationId: "42", privateKeyPem: "not a key", repository: "content" }), /could not be read/);
    assert.throws(() => gitHubAppTokenSource({ appId: "x", installationId: "42", privateKeyPem: pem, repository: "content" }), /numbers/);
  });
});

describe("configuration", () => {
  it("is disabled unless configured, and then nothing can be read", () => {
    assert.equal(contentSourceStatus({}).mode, "disabled");
    assert.throws(() => configuredContentSource({}), (e: unknown) => e instanceof ContentSourceError && e.kind === "not_configured");
  });

  it("local mode is refused on a hosted deployment", () => {
    for (const env of [{ VERCEL: "1" }, { VERCEL_ENV: "production" }, { VERCEL_ENV: "preview" }]) {
      assert.throws(() => configuredContentSource({ CONTENT_SOURCE_MODE: "local", CONTENT_SOURCE_REPOSITORY: REPOSITORY, CONTENT_SOURCE_LOCAL_PATH: "/x", ...env }), /local development only/);
    }
  });

  it("github mode needs a credential and a repository", () => {
    assert.throws(() => configuredContentSource({ CONTENT_SOURCE_MODE: "github", CONTENT_SOURCE_REPOSITORY: REPOSITORY }), /GitHub App or a read-only token/);
    assert.throws(() => configuredContentSource({ CONTENT_SOURCE_MODE: "github", CONTENT_SOURCE_TOKEN: TOKEN }), /owner\/name/);
    const ok = configuredContentSource({ CONTENT_SOURCE_MODE: "github", CONTENT_SOURCE_REPOSITORY: REPOSITORY, CONTENT_SOURCE_TOKEN: TOKEN });
    assert.equal(ok.provider.description, `GitHub ${REPOSITORY}`);
  });

  it("production refuses a static token and accepts only the GitHub App", () => {
    const base = { CONTENT_SOURCE_MODE: "github", CONTENT_SOURCE_REPOSITORY: REPOSITORY, CONTENT_SOURCE_TOKEN: TOKEN };
    assert.throws(() => configuredContentSource({ ...base, VERCEL_ENV: "production" }), /GitHub App only/);
    assert.equal(configuredContentSource({ ...base, VERCEL_ENV: "preview" }).provider.description, `GitHub ${REPOSITORY}`);
    const { privateKey } = generateKeyPairSync("rsa", { modulusLength: 2048 });
    const pem = privateKey.export({ type: "pkcs1", format: "pem" }).toString();
    const app = configuredContentSource({ ...base, VERCEL_ENV: "production", GITHUB_APP_ID: "7", GITHUB_APP_INSTALLATION_ID: "42", GITHUB_APP_PRIVATE_KEY: pem });
    assert.equal(app.status.credential, "github_app");
  });

  it("the status shown to admins never contains a credential", () => {
    const { privateKey } = generateKeyPairSync("rsa", { modulusLength: 2048 });
    const pem = privateKey.export({ type: "pkcs1", format: "pem" }).toString();
    const env = { CONTENT_SOURCE_MODE: "github", CONTENT_SOURCE_REPOSITORY: REPOSITORY, GITHUB_APP_ID: "7", GITHUB_APP_INSTALLATION_ID: "42", GITHUB_APP_PRIVATE_KEY: pem, CONTENT_SOURCE_TOKEN: TOKEN };
    const status = contentSourceStatus(env);
    assert.equal(status.credential, "github_app");
    const text = JSON.stringify(status) + JSON.stringify(configuredContentSource(env).status) + configuredContentSource(env).provider.description;
    assert.ok(!text.includes(TOKEN) && !text.includes("PRIVATE KEY"));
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
