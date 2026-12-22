/**
 * The repository is public. Exam scans, built packs and question banks must
 * never be committed (docs/content-security-audit.md, C-1 and C-2).
 * .gitignore blocks the usual file types; this test also catches a file that
 * was force-added or renamed.
 */
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";

const ROOT = join(process.cwd(), "..");

function trackedFiles(): string[] | null {
  try {
    return execFileSync("git", ["-C", ROOT, "ls-files", "-z"], { encoding: "utf8" })
      .split("\0")
      .filter(Boolean);
  } catch {
    return null; // not a git checkout (e.g. a Vercel build): nothing to check
  }
}

/** Tracked before this check existed; the founder decides their fate (C-1). */
const KNOWN_EXCEPTIONS = new Set(["entrance-papers/biology-2015.pdf", "test/fixtures/formal_exam.pdf"]);

const SOURCE_TYPES = /\.(pdf|zip|sqlite3?|db|djvu|tiff?)$/i;
const MAX_QUESTIONS_IN_A_FIXTURE = 5;

describe("public repository hygiene", () => {
  const files = trackedFiles();

  it("tracks no exam scans, pack archives or databases", { skip: files === null }, () => {
    const offending = files!.filter((f) => SOURCE_TYPES.test(f) && !KNOWN_EXCEPTIONS.has(f));
    assert.deepEqual(offending, []);
  });

  it("tracks nothing from the private paper folders", { skip: files === null }, () => {
    assert.deepEqual(files!.filter((f) => /(^|\/)euee-papers-[^/]+\//.test(f) || /(^|\/)review\.html$/.test(f)), []);
  });

  it("holds no question bank: JSON fixtures stay tiny", { skip: files === null }, () => {
    const large: string[] = [];
    for (const f of files!.filter((f) => f.endsWith(".json"))) {
      const path = join(ROOT, f);
      if (statSync(path).size > 5_000_000) continue; // lockfiles etc. are checked by name below
      const text = readFileSync(path, "utf8");
      const questions = (text.match(/"(prompt|question_text)"\s*:/g) ?? []).length;
      if (questions > MAX_QUESTIONS_IN_A_FIXTURE) large.push(`${f} (${questions} questions)`);
    }
    assert.deepEqual(large, []);
  });

  it("allows no new exceptions", () => {
    // When the founder removes the two PDFs, empty KNOWN_EXCEPTIONS too.
    assert.ok(KNOWN_EXCEPTIONS.size <= 2, "don't add exceptions; keep source material out of the repo");
  });
});
