/**
 * Reads a local clone of the content repository at a pinned commit, with
 * `git` (no shell). For local development and the release-candidate tool;
 * not for a hosted deployment.
 */
import { execFile } from "node:child_process";
import { ContentSourceError } from "./errors.ts";
import {
  MAX_SOURCE_FILE_BYTES,
  assertCommitSha,
  assertRef,
  assertRepoPath,
  type ContentSourceProvider,
} from "./provider.ts";

export interface LocalGitProviderOptions {
  /** Absolute path of the clone. */
  root: string;
  timeoutMs?: number;
}

export class LocalGitProvider implements ContentSourceProvider {
  readonly description: string;
  private readonly root: string;
  private readonly timeoutMs: number;

  constructor(options: LocalGitProviderOptions) {
    if (!options.root || !options.root.startsWith("/")) {
      throw new ContentSourceError("not_configured", "The local content source needs an absolute path.");
    }
    this.root = options.root;
    this.timeoutMs = options.timeoutMs ?? 10_000;
    this.description = "local clone";
  }

  private git(args: string[], maxBuffer: number): Promise<Buffer> {
    return new Promise((resolve, reject) => {
      execFile(
        "git",
        ["-C", this.root, "-c", "core.quotepath=off", ...args],
        { encoding: "buffer", maxBuffer, timeout: this.timeoutMs, env: { PATH: process.env.PATH ?? "/usr/bin:/bin", LANG: "C" } as unknown as NodeJS.ProcessEnv },
        (error, stdout, stderr) => {
          if (!error) return resolve(stdout);
          const err = error as NodeJS.ErrnoException & { killed?: boolean; code?: unknown };
          if (err.killed) return reject(new ContentSourceError("timeout", "Reading the local content repository timed out."));
          if (err.code === "ENOENT") return reject(new ContentSourceError("not_configured", "git is not installed."));
          if (err.code === "ERR_CHILD_PROCESS_STDIO_MAXBUFFER") {
            return reject(new ContentSourceError("invalid_response", "A file in the content repository is too large."));
          }
          const text = stderr.toString("utf8");
          if (/not a git repository|cannot change to/i.test(text)) {
            return reject(new ContentSourceError("not_configured", "The local content path is not a git clone."));
          }
          reject(new ContentSourceError("not_found", "No such commit or file in the local content repository."));
        },
      );
    });
  }

  async resolveCommit(ref: string): Promise<string> {
    assertRef(ref);
    const out = await this.git(["rev-parse", "--verify", "--end-of-options", `${ref}^{commit}`], 4096);
    return assertCommitSha(out.toString("utf8").trim());
  }

  async readFile(commitSha: string, path: string): Promise<Uint8Array> {
    assertCommitSha(commitSha);
    assertRepoPath(path);
    const bytes = await this.git(["cat-file", "blob", `${commitSha}:${path}`], MAX_SOURCE_FILE_BYTES + 1);
    if (bytes.byteLength > MAX_SOURCE_FILE_BYTES) {
      throw new ContentSourceError("invalid_response", "A file in the content repository is too large.");
    }
    return new Uint8Array(bytes);
  }
}
