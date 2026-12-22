/**
 * An in-memory content repository: commits are maps of path → bytes. Used by
 * tests (and usable for a demo) with no network and no git. `fail` injects
 * provider failures to test outage, authentication and rate-limit handling.
 */
import { ContentSourceError, type ContentSourceErrorKind } from "./errors.ts";
import { assertCommitSha, assertRef, assertRepoPath, type ContentSourceProvider } from "./provider.ts";

export interface MemoryCommit {
  files: Record<string, Uint8Array | string>;
}

export class MemoryProvider implements ContentSourceProvider {
  readonly description = "in-memory repository";
  readonly commits = new Map<string, Map<string, Uint8Array>>();
  readonly refs = new Map<string, string>();
  /** Set to make every call fail with this kind. */
  fail: ContentSourceErrorKind | null = null;
  /** Every call, for assertions. */
  readonly calls: string[] = [];

  addCommit(sha: string, files: Record<string, Uint8Array | string>, refs: string[] = []): void {
    assertCommitSha(sha);
    const map = new Map<string, Uint8Array>();
    for (const [path, value] of Object.entries(files)) {
      map.set(path, typeof value === "string" ? new TextEncoder().encode(value) : value);
    }
    this.commits.set(sha, map);
    for (const ref of refs) this.refs.set(ref, sha);
  }

  private check(): void {
    if (this.fail) throw new ContentSourceError(this.fail, `Injected failure: ${this.fail}.`);
  }

  async resolveCommit(ref: string): Promise<string> {
    this.calls.push(`resolve:${ref}`);
    this.check();
    assertRef(ref);
    if (this.commits.has(ref)) return ref;
    const sha = this.refs.get(ref);
    if (!sha) throw new ContentSourceError("not_found", "No such branch, tag or commit.");
    return sha;
  }

  async readFile(commitSha: string, path: string): Promise<Uint8Array> {
    this.calls.push(`read:${commitSha.slice(0, 7)}:${path}`);
    this.check();
    assertCommitSha(commitSha);
    assertRepoPath(path);
    const bytes = this.commits.get(commitSha)?.get(path);
    if (!bytes) throw new ContentSourceError("not_found", "No such commit or file.");
    return bytes;
  }
}
