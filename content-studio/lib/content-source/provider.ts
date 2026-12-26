/**
 * Where Content Studio reads the private content repository from.
 *
 * Every read names a full commit SHA, so what is imported is fixed: a branch
 * can move, a commit cannot. Implementations:
 *   - LocalGitProvider: a local clone, read with `git` at the pinned commit
 *     (never the working tree, so uncommitted or ignored files such as
 *     scans placed for builds can never be read).
 *   - MemoryProvider: in-memory, for tests, with failure injection.
 *   - GitHubProvider: the private GitHub repository through the REST API
 *     with a read-only credential, server side only.
 */
import { ContentSourceError } from "./errors.ts";

export interface ContentSourceProvider {
  /** Human-readable, credential-free description, e.g. "GitHub owner/repo". */
  readonly description: string;
  /** A branch, tag or SHA → the full 40-character commit SHA. */
  resolveCommit(ref: string): Promise<string>;
  /** The bytes of one file at one commit. */
  readFile(commitSha: string, path: string): Promise<Uint8Array>;
}

const SHA = /^[0-9a-f]{40}$/;
const REF = /^[A-Za-z0-9][A-Za-z0-9._/-]{0,199}$/;
const SAFE_SEGMENT = /^[A-Za-z0-9._-]{1,128}$/;

export function assertCommitSha(sha: string): string {
  if (typeof sha !== "string" || !SHA.test(sha)) {
    throw new ContentSourceError("invalid_request", "A commit must be a full 40-character SHA.");
  }
  return sha;
}

export function isCommitSha(value: string): boolean {
  return SHA.test(value);
}

/** A branch, tag or SHA the provider may resolve. Rejects option-like and odd input. */
export function assertRef(ref: string): string {
  if (typeof ref !== "string" || !REF.test(ref) || ref.includes("..") || ref.endsWith("/") || ref.endsWith(".lock")) {
    throw new ContentSourceError("invalid_request", "That is not a valid branch, tag or commit.");
  }
  return ref;
}

/** A relative path inside the repository: no absolute paths, no "..", no odd characters. */
export function assertRepoPath(path: string): string {
  if (typeof path !== "string" || path.length === 0 || path.length > 300) {
    throw new ContentSourceError("invalid_request", "Invalid repository path.");
  }
  const parts = path.split("/");
  if (parts.some((p) => !SAFE_SEGMENT.test(p) || p === "." || p === "..")) {
    throw new ContentSourceError("invalid_request", "Invalid repository path.");
  }
  return path;
}

export const MAX_SOURCE_FILE_BYTES = 4 * 1024 * 1024;
