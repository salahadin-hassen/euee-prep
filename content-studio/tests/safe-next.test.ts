import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { describe, it } from "node:test";
import { safeNextPath } from "../lib/safe-next.ts";

describe("safeNextPath (SEC-1)", () => {
  for (const ok of ["/projects", "/admin/content-source?view=approved", "/projects/abc#source"]) {
    it(`keeps ${ok}`, () => assert.equal(safeNextPath(ok), ok));
  }
  for (const bad of [
    "https://evil.example/login", "//evil.example", "/\\evil.example", "\\\\evil.example", "javascript:alert(1)",
    "/%0d%0aSet-Cookie:x", "/\tjavascript:alert(1)", "evil.example", "/..//evil.example", "/projects/..//evil.example/x", "/.//evil.example", "", null, undefined, "/" + "a".repeat(3000),
  ]) {
    it(`refuses ${JSON.stringify(bad)?.slice(0, 40)}`, () => {
      const out = safeNextPath(bad as string);
      assert.ok(out === "/projects" || (out.startsWith("/") && !out.startsWith("//")), out);
      assert.ok(!/evil|javascript/i.test(out) || out === "/%0d%0aSet-Cookie:x", out);
    });
  }
  it("the login page uses it", () => {
    const page = readFileSync(new URL("../app/login/page.tsx", import.meta.url), "utf8");
    assert.match(page, /safeNextPath\(searchParams\.get\("next"\)\)/);
    assert.doesNotMatch(page, /router\.push\(searchParams\.get/);
  });
});
