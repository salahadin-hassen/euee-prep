/**
 * Exam scans, built packs and question banks must never be committed
 * (docs/content-security-audit.md, C-1). .gitignore blocks the common file
 * types; this test also catches a file that was force-added or renamed, and
 * images or documents that could be scans.
 */
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";
import { forbiddenReason } from "../lib/repo-guard.ts";

const ROOT = join(process.cwd(), "..");

describe("the classifier", () => {
  const forbidden = [
    "entrance-papers/biology-2015.pdf",
    "test/fixtures/FORMAL_EXAM.PDF",
    "packs/biology-2017.zip",
    "backup/euee_prep.sqlite",
    "x/app.db",
    "scans/page-001.tiff",
    "notes/answers.docx",
    "bank/questions.csv",
    "android/upload.jks",
    "out/content-pack.json",
    "euee-papers-2016/physics/build.py",
    "nested/euee-papers-tools/check.sh",
    "biology/review.html",
    "docs/scan.png",
    "test/fixtures/page-003.jpg",
    "tools/content_pipeline/output/fig.webp",
  ];
  for (const path of forbidden) {
    it(`refuses ${path}`, () => assert.notEqual(forbiddenReason(path), null));
  }

  const allowed = [
    "android/app/src/main/res/mipmap-hdpi/ic_launcher.png",
    "ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@1x.png",
    "web/icons/Icon-192.png",
    "tools/icon/play-store-icon-512.png",
    "assets/fonts/STIXTwoText.ttf",
    "lib/main.dart",
    "content-studio/package.json",
  ];
  for (const path of allowed) {
    it(`allows ${path}`, () => assert.equal(forbiddenReason(path), null));
  }

  it("refuses a file holding a question bank, whatever its name", () => {
    const bank = JSON.stringify({
      questions: Array.from({ length: 40 }, (_, i) => ({ prompt: `q${i}`, correct_choice_index: 0 })),
    });
    assert.notEqual(forbiddenReason("lib/data/seed.json", bank), null);
    assert.notEqual(forbiddenReason("tools/dump.txt", bank), null);
  });

  it("allows a small fixture", () => {
    const fixture = JSON.stringify({
      questions: [
        { prompt: "q", correct_choice_index: 0 },
        { prompt: "r", correct_choice_index: 1 },
      ],
    });
    assert.equal(forbiddenReason("test/fixtures/pack.json", fixture), null);
  });
});

function trackedFiles(): string[] | null {
  try {
    return execFileSync("git", ["-C", ROOT, "ls-files", "-z", "--cached"], { encoding: "utf8" })
      .split("\0")
      .filter(Boolean);
  } catch {
    return null; // not a git checkout (e.g. a Vercel build): nothing to check
  }
}

describe("the repository", () => {
  const files = trackedFiles();

  it("tracks no exam material", { skip: files === null }, () => {
    const offending: string[] = [];
    for (const f of files!) {
      const path = join(ROOT, f);
      let text: string | undefined;
      try {
        if (statSync(path).size < 5_000_000) text = readFileSync(path, "utf8");
      } catch {
        // Deleted in the working tree but still tracked: judge by name.
      }
      const reason = forbiddenReason(f, text);
      if (reason) offending.push(`${f}: ${reason}`);
    }
    assert.deepEqual(offending, []);
  });
});
