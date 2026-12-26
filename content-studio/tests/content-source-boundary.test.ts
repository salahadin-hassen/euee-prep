/**
 * The private content repository is read only on the server
 * (docs/content-pipeline.md, "Security"). These checks scan the codebase so a
 * change that would leak repository access or a credential to the browser
 * fails the test suite.
 */
import assert from "node:assert/strict";
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";

const ROOT = process.cwd();

function walk(dir: string, out: string[] = []): string[] {
  for (const name of readdirSync(join(ROOT, dir))) {
    if (name === "node_modules" || name.startsWith(".")) continue;
    const path = join(dir, name);
    if (statSync(join(ROOT, path)).isDirectory()) walk(path, out);
    else if (/\.(ts|tsx|js|mjs)$/.test(name)) out.push(path);
  }
  return out;
}

const read = (path: string) => readFileSync(join(ROOT, path), "utf8");
const SOURCE = [...walk("app"), ...walk("lib"), ...walk("components")];
const CREDENTIAL_VARS = ["GITHUB_APP_PRIVATE_KEY", "GITHUB_APP_ID", "GITHUB_APP_INSTALLATION_ID", "CONTENT_SOURCE_TOKEN"];

describe("content source boundary", () => {
  it("no client component imports the content source or the import pipeline", () => {
    for (const file of SOURCE.filter((f) => /^["']use client["'];/m.test(read(f)))) {
      assert.doesNotMatch(read(file), /content-source|content-pipeline/, `${file} is a client component`);
    }
  });

  it("only server modules and server actions import the content source", () => {
    for (const file of SOURCE.filter((f) => /lib\/content-(source|pipeline)\//.test(read(f)))) {
      const ok = file.startsWith("lib/") || /^["']use server["'];/m.test(read(file)) || /\/page\.tsx$/.test(file);
      assert.ok(ok, `${file} imports the content source but is not a server module`);
      assert.doesNotMatch(read(file), /^["']use client["'];/m);
    }
  });

  it("the site holds no credential for the private repository, under any name", () => {
    for (const file of SOURCE) {
      const source = read(file);
      assert.doesNotMatch(source, /NEXT_PUBLIC_[A-Z_]*(GITHUB|CONTENT_SOURCE|TOKEN|PRIVATE_KEY)/, `${file} exposes a credential to the browser`);
      for (const name of CREDENTIAL_VARS) {
        assert.ok(!source.includes(`env.${name}`) && !source.includes(`env["${name}"]`), `${file} reads ${name}; the studio does not connect to the repository`);
      }
    }
  });

  it("next.config exposes no content source variable", () => {
    const configs = readdirSync(ROOT).filter((f) => /^next\.config\./.test(f));
    for (const f of configs) assert.doesNotMatch(read(f), /CONTENT_SOURCE|GITHUB_APP/);
  });
});
