/**
 * The repository guard (lib/repo-guard.ts, scripts/repo-guard.ts): credential
 * shapes, environment files, renamed scans, and a scan that a pull request
 * adds in one commit and deletes in the next.
 */
import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { describe, it } from "node:test";
import { binaryKind, forbiddenReason, secretKind } from "../lib/repo-guard.ts";

// Fake credentials, assembled at run time so this file holds none.
const fake = {
  jwt: "ey" + "J" + "a".repeat(30) + "." + "b".repeat(30) + "." + "c".repeat(20),
  sbSecret: "sb_" + "secret_" + "x".repeat(24),
  pem: "-----BEGIN RSA " + "PRIVATE KEY-----\nabc\n",
  ghToken: "gh" + "s_" + "A".repeat(36),
  oauth: "GOC" + "SPX-" + "z".repeat(28),
  dbUrl: "postgres" + "ql://postgres:" + "hunter2hunter2" + "@db.example.supabase.co:5432/postgres",
};

describe("secret shapes", () => {
  for (const [name, value] of Object.entries(fake)) {
    it(`finds a ${name}`, () => assert.notEqual(secretKind(`const x = "${value}";`), null));
  }
  it("names the kind, never the value", () => {
    const kind = secretKind(fake.ghToken)!;
    assert.ok(!kind.includes(fake.ghToken.slice(4)));
  });
  it("allows ordinary code and a local test database URL", () => {
    assert.equal(secretKind("const key = process.env.SUPABASE_SERVICE_ROLE_KEY;"), null);
    assert.equal(secretKind("postgres" + "ql://postgres:postgres@localhost:5432/studio"), null);
  });
  it("refuses a source file holding a credential", () => {
    assert.match(forbiddenReason("lib/config.ts", `export const k = "${fake.sbSecret}";`) ?? "", /Supabase secret/);
  });
});

describe("file names", () => {
  for (const path of [".env", "content-studio/.env.local", "content-studio/.env.production", "android/key.properties", "certs/app.pem"]) {
    it(`refuses ${path}`, () => assert.notEqual(forbiddenReason(path), null));
  }
  it("keeps the text of notes out", () => {
    assert.notEqual(forbiddenReason("assets/trial/biology-9.json", "{}"), null);
    assert.equal(forbiddenReason("assets/trial/.gitkeep", ""), null);
    assert.notEqual(forbiddenReason("assets/notes/biology-9.json", '{"units": [{"unit": 1, "sections": []}]}'), null);
    assert.equal(forbiddenReason("assets/notes/biology-9.json", '{"units": [{"unit": 1, "title": "Cells", "asked": 3}]}'), null);
  });
  it("allows .env.example", () => assert.equal(forbiddenReason("content-studio/.env.example", "A=\nB=\n"), null));
});

describe("content sniffing", () => {
  it("sees a PDF whatever its name", () => assert.equal(binaryKind(Buffer.from("%PDF-1.7\n")), "PDF document"));
  it("sees a ZIP", () => assert.equal(binaryKind(Buffer.from([0x50, 0x4b, 0x03, 0x04, 0])), "ZIP archive"));
  it("ignores text", () => assert.equal(binaryKind(Buffer.from("hello")), null));
});

describe("scripts/repo-guard.ts --range", () => {
  const script = join(process.cwd(), "scripts", "repo-guard.ts");
  const run = (cwd: string, args: string[]) =>
    spawnSync(process.execPath, ["--experimental-strip-types", script, ...args], { cwd, encoding: "utf8" });

  function repo(): { dir: string; git: (...a: string[]) => string } {
    const dir = mkdtempSync(join(tmpdir(), "repo-guard-"));
    const git = (...a: string[]) => execFileSync("git", ["-C", dir, "-c", "user.name=t", "-c", "user.email=t@example.invalid", ...a], { encoding: "utf8" });
    git("init", "-q", "-b", "main");
    writeFileSync(join(dir, "README.md"), "hi\n");
    git("add", "."); git("commit", "-q", "-m", "base");
    return { dir, git };
  }

  it("fails when a commit added a scan that a later commit deleted", () => {
    const { dir, git } = repo();
    try {
      writeFileSync(join(dir, "notes.txt"), "%PDF-1.4\nscan bytes\n");
      git("add", "."); git("commit", "-q", "-m", "add");
      git("rm", "-q", "notes.txt"); git("commit", "-q", "-m", "remove");
      assert.equal(run(dir, ["--tree"]).status, 0, "the final tree is clean");
      const r = run(dir, ["--range", "HEAD~2..HEAD"]);
      assert.equal(r.status, 1);
      assert.match(r.stderr, /notes\.txt: content is a PDF document/);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });

  it("fails on a credential and does not print it", () => {
    const { dir, git } = repo();
    try {
      writeFileSync(join(dir, "config.ts"), `export const t = "${fake.ghToken}";\n`);
      git("add", "."); git("commit", "-q", "-m", "oops");
      const r = run(dir, ["--range", "HEAD~1..HEAD"]);
      assert.equal(r.status, 1);
      assert.match(r.stderr, /config\.ts: contains a GitHub token/);
      assert.ok(!(r.stdout + r.stderr).includes(fake.ghToken));
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });

  const check = (setup: (dir: string, git: (...a: string[]) => string) => void, range: string) => {
    const { dir, git } = repo();
    try {
      setup(dir, git);
      return run(dir, ["--range", range]);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  };
  const add = (name: string, content: string | Buffer) => (dir: string, git: (...a: string[]) => string) => {
    writeFileSync(join(dir, name), content);
    git("add", "."); git("commit", "-q", "-m", "add");
  };

  it("fails on what it cannot read, and on renamed images", () => {
    for (const [name, content, why] of [
      ["data.bin", Buffer.from([1, 2, 0, 3]), /unrecognised binary/],
      ["big.txt", "a".repeat(5_000_001), /too large to check/],
      ["scan.txt", Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0]), /PNG image/],
      ["bank.sql", '"prompt": "x", '.repeat(11), /question fields/],
    ] as const) {
      const r = check(add(name, content), "HEAD~1..HEAD");
      assert.equal(r.status, 1, name);
      assert.match(r.stderr, why);
    }
  });

  it("sees a file added inside a merge commit", () => {
    const r = check((dir, git) => {
      git("checkout", "-q", "-b", "side");
      add("b.txt", "b\n")(dir, git);
      git("checkout", "-q", "main");
      add("c.txt", "c\n")(dir, git);
      git("merge", "-q", "--no-commit", "--no-ff", "side");
      writeFileSync(join(dir, "smuggled.txt"), "%PDF-1.4\n");
      git("add", "."); git("commit", "-q", "-m", "merge");
      git("rm", "-q", "smuggled.txt"); git("commit", "-q", "-m", "clean");
    }, "HEAD~2..HEAD");
    assert.equal(r.status, 1);
    assert.match(r.stderr, /smuggled\.txt/);
  });

  it("passes a clean range", () => {
    const { dir, git } = repo();
    try {
      writeFileSync(join(dir, "a.ts"), "export const a = 1;\n");
      git("add", "."); git("commit", "-q", "-m", "a");
      assert.equal(run(dir, ["--range", "HEAD~1..HEAD"]).status, 0);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });
});
