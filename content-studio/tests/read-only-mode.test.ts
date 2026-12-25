/**
 * Previews share the production Supabase project, so they must not be able to
 * change anything (lib/deployment-mode.ts, docs/deployment-plan.md).
 *
 * 1. The mode itself: only a Vercel production deployment may write.
 * 2. The proxy gate: in read-only mode every request that could write
 *    (server actions are POSTs) is refused before Supabase is touched.
 * 3. Coverage: every server action, API route and client component in the
 *    codebase is scanned, so a new write path without a guard fails this test.
 */
import assert from "node:assert/strict";
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import { describe, it } from "node:test";
import {
  READ_ONLY_ALLOWED_POSTS,
  StudioReadOnlyError,
  assertStudioWritable,
  readOnlyRejection,
  studioWriteMode,
  writeBlockedMessage,
} from "../lib/deployment-mode.ts";

const PRODUCTION = { VERCEL_ENV: "production" };
const PREVIEW = { VERCEL_ENV: "preview" };

describe("write mode", () => {
  const cases: [string, Record<string, string>, boolean][] = [
    ["Vercel production", PRODUCTION, true],
    ["production, emergency switch on", { VERCEL_ENV: "production", STUDIO_READ_ONLY: "true" }, false],
    ["production, emergency switch set to anything else", { VERCEL_ENV: "production", STUDIO_READ_ONLY: "1" }, true],
    ["Vercel preview", PREVIEW, false],
    ["preview cannot be opened by the local flag", { VERCEL_ENV: "preview", STUDIO_ALLOW_LOCAL_WRITES: "true" }, false],
    ["preview cannot be opened by STUDIO_READ_ONLY=false", { VERCEL_ENV: "preview", STUDIO_READ_ONLY: "false" }, false],
    ["Vercel development", { VERCEL_ENV: "development" }, false],
    ["on Vercel, VERCEL_ENV missing", { VERCEL: "1" }, false],
    ["on Vercel, VERCEL_ENV missing, local flag set", { VERCEL: "1", STUDIO_ALLOW_LOCAL_WRITES: "true" }, false],
    ["unknown VERCEL_ENV", { VERCEL_ENV: "staging" }, false],
    ["VERCEL_ENV in the wrong case", { VERCEL_ENV: "Production" }, false],
    ["empty VERCEL_ENV", { VERCEL_ENV: "" }, false],
    ["local, no flag", {}, false],
    ["local, flag set", { STUDIO_ALLOW_LOCAL_WRITES: "true" }, true],
    ["local, flag set to anything but true", { STUDIO_ALLOW_LOCAL_WRITES: "1" }, false],
  ];
  for (const [name, env, writable] of cases) {
    it(`${name} → ${writable ? "writable" : "read-only"}`, () => {
      assert.equal(studioWriteMode(env).writable, writable);
      assert.equal(writeBlockedMessage(env) === null, writable);
      if (writable) assert.doesNotThrow(() => assertStudioWritable(env));
      else assert.throws(() => assertStudioWritable(env), StudioReadOnlyError);
    });
  }
});

describe("proxy gate", () => {
  const writePaths = [
    "/projects/abc", // server actions post to the page they are on
    "/projects/abc/review",
    "/projects/abc/extract",
    "/projects/new",
    "/api/worker/complete",
    "/api/worker/page-result",
    "/api/worker/claim-next",
    "/api/worker/asset",
    "/api/published-papers",
    "/login",
  ];

  for (const method of ["POST", "PUT", "PATCH", "DELETE", "post"]) {
    it(`${method} is refused everywhere on a preview`, async () => {
      for (const path of writePaths) {
        const response = readOnlyRejection(method, path, PREVIEW);
        assert.ok(response, `${method} ${path} must be refused`);
        assert.equal(response.status, 403);
        assert.equal(response.headers.get("X-Studio-Read-Only"), "1");
        assert.match((await response.json()).error, /read-only/);
      }
    });
  }

  it("reads still work on a preview", () => {
    for (const method of ["GET", "HEAD", "OPTIONS"]) {
      for (const path of writePaths) assert.equal(readOnlyRejection(method, path, PREVIEW), null);
    }
  });

  it("only the CSP report endpoint may receive a POST on a preview", () => {
    assert.deepEqual([...READ_ONLY_ALLOWED_POSTS], ["/api/csp-report"]);
    assert.equal(readOnlyRejection("POST", "/api/csp-report", PREVIEW), null);
    assert.ok(readOnlyRejection("POST", "/api/csp-report/", PREVIEW));
    assert.ok(readOnlyRejection("POST", "/api/csp-report/x", PREVIEW));
  });

  it("the CSP report endpoint cannot reach Supabase", () => {
    const route = read("app/api/csp-report/route.ts");
    assert.doesNotMatch(route, /supabase|createClient|createServiceClient|fetch\(/i);
  });

  it("production lets every request through", () => {
    for (const method of ["GET", "POST", "PUT", "PATCH", "DELETE"]) {
      for (const path of writePaths) assert.equal(readOnlyRejection(method, path, PRODUCTION), null);
    }
  });

  it("proxy.ts applies the gate before it creates a Supabase client", () => {
    const proxy = read("proxy.ts");
    const gate = proxy.indexOf("readOnlyRejection(request.method");
    const supabase = proxy.indexOf("createServerClient(");
    assert.ok(gate > 0 && supabase > 0 && gate < supabase);
    assert.match(proxy, /if \(blocked\) return blocked;/);
  });

  it("the proxy runs for API routes and pages", () => {
    const matcher = /matcher:\s*\["([^"]+)"\]/.exec(read("proxy.ts"))![1];
    const re = new RegExp(`^${matcher}$`);
    for (const path of writePaths) assert.ok(re.test(path), `proxy must run on ${path}`);
  });
});

// ── Coverage: every write path in the codebase is guarded ───────────────────

const ROOT = process.cwd();

function read(path: string): string {
  return readFileSync(join(ROOT, path), "utf8");
}

function walk(dir: string, out: string[] = []): string[] {
  for (const name of readdirSync(join(ROOT, dir))) {
    if (name === "node_modules" || name.startsWith(".")) continue;
    const path = join(dir, name);
    if (statSync(join(ROOT, path)).isDirectory()) walk(path, out);
    else if (/\.(ts|tsx)$/.test(name) && !/\.test\.tsx?$/.test(name)) out.push(path);
  }
  return out;
}

const SOURCE = [...walk("app"), ...walk("lib"), ...walk("components")];

/** Anything that can change Supabase data or start the worker. */
const WRITE_CALL =
  /\.(rpc|insert|update|upsert|delete|upload|remove|move|copy|createSignedUploadUrl|uploadToSignedUrl)\(|publishApprovedProject\(|dispatchExtractionWorker\(/;

/** Exported functions of a "use server" file, with their bodies. */
function exportedFunctions(source: string): { name: string; body: string }[] {
  const out: { name: string; body: string }[] = [];
  const re = /export async function (\w+)\s*\(/g;
  let match: RegExpExecArray | null;
  while ((match = re.exec(source))) {
    // Skip the parameter list, then take the body by brace matching.
    let i = match.index + match[0].length;
    for (let depth = 1; depth > 0; i++) {
      if (source[i] === "(") depth++;
      else if (source[i] === ")") depth--;
    }
    // The body is the last "{" before a newline on the signature's final line.
    let start = source.indexOf("{\n", i);
    while (source[start - 1] !== " " || !/[)>] $/.test(source.slice(start - 2, start))) {
      start = source.indexOf("{\n", start + 1);
    }
    let depth = 0;
    let end = start;
    for (; end < source.length; end++) {
      if (source[end] === "{") depth++;
      else if (source[end] === "}" && --depth === 0) break;
    }
    out.push({ name: match[1], body: source.slice(start + 1, end) });
  }
  return out;
}

/** Read-only server actions, checked to contain no write call. */
const READ_ONLY_ACTIONS = new Set(["listNotifications", "getUnreadCount", "exportContentPack"]);

describe("every write path is guarded", () => {
  const serverActionFiles = SOURCE.filter((f) => /^["']use server["'];/m.test(read(f)));

  it("finds the server actions", () => {
    assert.ok(serverActionFiles.length >= 14, `found ${serverActionFiles.length}`);
  });

  for (const file of serverActionFiles) {
    const rel = relative(ROOT, join(ROOT, file));
    for (const fn of exportedFunctions(read(file))) {
      if (READ_ONLY_ACTIONS.has(fn.name)) {
        it(`${rel} ${fn.name} is read-only`, () => {
          assert.doesNotMatch(fn.body, WRITE_CALL, `${fn.name} writes; guard it and remove it from READ_ONLY_ACTIONS`);
        });
        continue;
      }
      it(`${rel} ${fn.name} checks the write mode first`, () => {
        assert.match(
          fn.body.trimStart(),
          /^assertStudioWritable\(\);/,
          `${fn.name} must start with assertStudioWritable();`,
        );
      });
    }
  }

  const routes = SOURCE.filter((f) => /^app\/api\/.+\/route\.ts$/.test(f));
  for (const route of routes) {
    const source = read(route);
    const writesMethods = /export (async )?function (POST|PUT|PATCH|DELETE)\b/.test(source);
    if (!writesMethods) {
      it(`${route} only answers reads`, () => {
        assert.doesNotMatch(source, WRITE_CALL);
      });
      continue;
    }
    if (route === "app/api/csp-report/route.ts") continue; // checked above
    it(`${route} is refused when read-only`, () => {
      assert.match(
        source,
        /requireWorkerSecret\(request\)|assertStudioWritable\(|writeBlockedMessage\(/,
        "a write route must call requireWorkerSecret, assertStudioWritable or writeBlockedMessage",
      );
    });
  }

  it("the worker secret check refuses first when read-only", () => {
    const auth = read("lib/worker/auth.ts");
    const body = auth.slice(auth.indexOf("export function requireWorkerSecret"));
    const guard = body.indexOf("writeBlockedMessage()");
    const secret = body.indexOf("WORKER_SHARED_SECRET");
    assert.ok(guard > 0 && guard < secret);
  });

  it("publishing and the worker dispatch check the mode themselves", () => {
    assert.match(read("lib/publish-pack.ts"), /const blocked = writeBlockedMessage\(env\);\s*if \(blocked\) return failed\(blocked\);/);
    assert.match(read("lib/github/dispatch.ts"), /const blocked = writeBlockedMessage\(\);\s*if \(blocked\) return/);
  });

  it("client components write only through a server-issued upload token", () => {
    for (const file of SOURCE.filter((f) => /^["']use client["'];/m.test(read(f)))) {
      const source = read(file);
      const calls = source.match(new RegExp(WRITE_CALL.source, "g")) ?? [];
      for (const call of calls) {
        // uploadToSignedUrl needs a token from prepareSourceDocumentUpload,
        // a guarded server action, so it can't run on a preview.
        assert.equal(call, ".uploadToSignedUrl(", `${file} calls ${call} from the browser`);
      }
    }
  });

  it("only server code holds the service role", () => {
    const users = SOURCE.filter((f) => read(f).includes("createServiceClient(")).sort();
    for (const file of users) {
      assert.ok(
        file === "lib/supabase/service.ts" ||
          file.startsWith("app/api/worker/") ||
          file === "app/api/published-papers/route.ts" ||
          file === "app/api/papers/[packId]/[version]/download/route.ts" ||
          file === "app/api/notes/route.ts" ||
          file === "app/api/notes/[subject]/[version]/download/route.ts" ||
          file === "lib/api-deps.ts",
        `${file} uses the service role`,
      );
    }
  });

  it("the download endpoint's log write is behind the read-only gate", () => {
    const route = read("app/api/papers/[packId]/[version]/download/route.ts");
    assert.match(route, /handlePaperDownload\(/);
    const lib = read("lib/paper-download.ts");
    const handler = lib.slice(lib.indexOf("export async function handlePaperDownload"));
    const gate = handler.indexOf("writeBlockedMessage(env)");
    assert.ok(gate > 0, "handlePaperDownload must check writeBlockedMessage");
    for (const call of ["deps.findPaper(", "deps.recordDownload(", "deps.signUrl("]) {
      assert.ok(handler.indexOf(call) > gate, `${call} must come after the read-only gate`);
    }
  });
});
