/**
 * Refuses exam material, built packs, question banks and credentials in this
 * public repository, in the current tree or in any commit of a range.
 *
 *   node --experimental-strip-types scripts/repo-guard.ts --tree
 *   node --experimental-strip-types scripts/repo-guard.ts --range origin/master..HEAD
 *
 * --range checks every file each commit in the range adds or changes, so a
 * scan added in one commit and deleted in a later one still fails: merging
 * without squashing would otherwise bring it into history (docs/git-history-cleanup.md).
 * Output names files and the kind of problem only, never the matching text.
 */
import { execFileSync } from "node:child_process";
import { binaryKind, forbiddenReason } from "../lib/repo-guard.ts";

const ROOT = execFileSync("git", ["rev-parse", "--show-toplevel"], { encoding: "utf8" }).trim();
const MAX_TEXT_BYTES = 5_000_000;
/** Binary files that are part of the build and may be committed. */
const ALLOWED_BINARY = [
  /^android\/gradle\/wrapper\/gradle-wrapper\.jar$/,
  /^assets\/fonts\/[A-Za-z0-9]+\.ttf$/,
  /^(admin|content-studio)\/app\/hanken-grotesk\.ttf$/,
  /^windows\/runner\/resources\/app_icon\.ico$/,
];

function git(args: string[]): Buffer {
  return execFileSync("git", ["-C", ROOT, ...args], { maxBuffer: 256 * 1024 * 1024 });
}

/** Problem with one blob at a path, or null. */
export function blobProblem(path: string, bytes: Buffer): string | null {
  const kind = binaryKind(bytes);
  if (kind && !ALLOWED_BINARY.some((re) => re.test(path))) {
    // A real image, named as one, in one of the app's icon folders.
    const isAllowedImage = kind.endsWith(" image") && /\.(png|jpe?g|webp|gif)$/i.test(path) && forbiddenReason(path) === null;
    return isAllowedImage ? null : `content is a ${kind}`;
  }
  const named = forbiddenReason(path);
  if (named || kind) return named;
  // What cannot be read cannot be cleared, so it is refused.
  if (bytes.length > MAX_TEXT_BYTES) return "too large to check";
  if (bytes.includes(0)) return ALLOWED_BINARY.some((re) => re.test(path)) ? null : "unrecognised binary file";
  return forbiddenReason(path, bytes.toString("utf8"));
}

function checkTree(): string[] {
  const out: string[] = [];
  const paths = git(["ls-files", "-z"]).toString("utf8").split("\0").filter(Boolean);
  for (const path of paths) {
    let bytes: Buffer;
    try {
      bytes = git(["cat-file", "blob", `:${path}`]);
    } catch {
      continue; // a submodule or an unreadable entry: nothing to check
    }
    const problem = blobProblem(path, bytes);
    if (problem) out.push(`${path}: ${problem}`);
  }
  return out;
}

function checkRange(range: string): string[] {
  const out: string[] = [];
  const commits = git(["rev-list", range]).toString("utf8").split("\n").filter(Boolean);
  for (const commit of commits) {
    // -c: for a merge, the files that differ from every parent, which is where
    // something added while merging shows up.
    const changed = git(["diff-tree", "-c", "--no-commit-id", "--root", "-r", "-z", "--diff-filter=ACMR", "--name-only", commit])
      .toString("utf8").split("\0").filter(Boolean);
    for (const path of changed) {
      const problem = blobProblem(path, git(["cat-file", "blob", `${commit}:${path}`]));
      if (problem) out.push(`${commit.slice(0, 12)} ${path}: ${problem}`);
    }
  }
  console.log(`checked ${commits.length} commit(s) in ${range}`);
  return out;
}

const args = process.argv.slice(2);
const rangeAt = args.indexOf("--range");
const problems = rangeAt >= 0 ? checkRange(args[rangeAt + 1] ?? "") : checkTree();
for (const p of problems) console.error(`FAIL ${p}`);
console.log(problems.length === 0 ? "OK" : `${problems.length} problem(s)`);
process.exit(problems.length === 0 ? 0 : 1);
