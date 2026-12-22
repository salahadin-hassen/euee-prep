/**
 * One pinned commit of the content repository, with every file read checked
 * against its manifest.json (SHA-256 and size).
 *
 * Trust: the commit SHA pins the content (git content-addressing), and the
 * manifest at that commit lists every committed file's hash. A file the
 * manifest does not list, or whose bytes differ from it, is refused, so a
 * truncated, substituted or corrupted response cannot be imported.
 */
import { createHash } from "node:crypto";
import { ContentSourceError } from "./errors.ts";
import { assertCommitSha, assertRepoPath, isCommitSha, assertRef, type ContentSourceProvider } from "./provider.ts";

export interface ManifestEntry {
  path: string;
  sha256: string;
  size_bytes: number;
}

export interface CatalogPaper {
  paper_key: string;
  year: number;
  folder: string;
  subject_title: string;
  subject_slug: string;
  stream: "natural_science" | "social_science";
  pack_id: string;
  title: string;
  question_file: string;
  question_count: number;
  first_number: number;
  last_number: number;
  figures: number[];
  figures_withheld: number[];
  published: null | { pack_version: string; question_count: number; storage_path: string; published_at: string };
  trial_recommended?: boolean;
  pack_id_collision: string | null;
  known_limits: string | null;
}

export interface SourceScan {
  file: string;
  sha256: string;
  size_bytes: number;
  held_in_git: boolean;
}

export interface PaperProvenance {
  paper_key: string;
  pack_id: string;
  description?: string;
  booklet_code: string | null;
  source_scans: SourceScan[];
  reported_origin: string | null;
  origin_verified: boolean;
  rights_basis: string;
  explanation_origin?: string;
  known_limits: string | null;
}

export interface SourceSnapshot {
  repository: string;
  commitSha: string;
  manifestSha256: string;
  manifest: ReadonlyMap<string, ManifestEntry>;
  papers: CatalogPaper[];
  provenance: ReadonlyMap<string, PaperProvenance>;
  /** Reads a file listed in the manifest and checks its hash and size. */
  readVerified(path: string): Promise<Uint8Array>;
}

const HEX64 = /^[0-9a-f]{64}$/;

export function sha256Hex(bytes: Uint8Array | string): string {
  return createHash("sha256").update(bytes).digest("hex");
}

function parseJson<T>(bytes: Uint8Array, what: string): T {
  try {
    return JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(bytes)) as T;
  } catch {
    throw new ContentSourceError("integrity", `${what} is not valid UTF-8 JSON.`);
  }
}

export function parseManifest(bytes: Uint8Array): Map<string, ManifestEntry> {
  const doc = parseJson<{ files?: unknown; file_count?: unknown; total_bytes?: unknown }>(bytes, "manifest.json");
  if (!doc || !Array.isArray(doc.files) || doc.files.length === 0) {
    throw new ContentSourceError("integrity", "manifest.json has no file list.");
  }
  const map = new Map<string, ManifestEntry>();
  let total = 0;
  for (const raw of doc.files as unknown[]) {
    const e = raw as Partial<ManifestEntry>;
    if (!e || typeof e.path !== "string" || typeof e.sha256 !== "string" || !HEX64.test(e.sha256)
        || typeof e.size_bytes !== "number" || !Number.isInteger(e.size_bytes) || e.size_bytes < 0) {
      throw new ContentSourceError("integrity", "manifest.json has a malformed entry.");
    }
    try {
      assertRepoPath(e.path);
    } catch {
      throw new ContentSourceError("integrity", "manifest.json lists an invalid path.");
    }
    if (map.has(e.path) || e.path === "manifest.json") {
      throw new ContentSourceError("integrity", "manifest.json lists a file twice or lists itself.");
    }
    map.set(e.path, { path: e.path, sha256: e.sha256, size_bytes: e.size_bytes });
    total += e.size_bytes;
  }
  if (doc.file_count !== undefined && doc.file_count !== map.size) {
    throw new ContentSourceError("integrity", "manifest.json file_count does not match its file list.");
  }
  if (doc.total_bytes !== undefined && doc.total_bytes !== total) {
    throw new ContentSourceError("integrity", "manifest.json total_bytes does not match its file list.");
  }
  return map;
}

/**
 * Resolves `ref` to a commit (a full SHA is used as given) and loads the
 * manifest, catalog and provenance records at that commit.
 */
export async function loadSnapshot(
  provider: ContentSourceProvider,
  repository: string,
  ref: string,
): Promise<SourceSnapshot> {
  const commitSha = isCommitSha(ref) ? ref : await provider.resolveCommit(assertRef(ref));
  assertCommitSha(commitSha);
  const manifestBytes = await provider.readFile(commitSha, "manifest.json");
  const manifest = parseManifest(manifestBytes);
  const manifestSha256 = sha256Hex(manifestBytes);

  const readVerified = async (path: string): Promise<Uint8Array> => {
    assertRepoPath(path);
    const entry = manifest.get(path);
    if (!entry) throw new ContentSourceError("integrity", `${path} is not listed in manifest.json.`);
    const bytes = await provider.readFile(commitSha, path);
    if (bytes.byteLength !== entry.size_bytes || sha256Hex(bytes) !== entry.sha256) {
      throw new ContentSourceError("integrity", `${path} does not match its manifest hash.`);
    }
    return bytes;
  };

  const catalog = parseJson<{ papers?: unknown }>(await readVerified("catalog/papers.json"), "catalog/papers.json");
  const sources = parseJson<{ papers?: unknown }>(await readVerified("provenance/sources.json"), "provenance/sources.json");
  if (!Array.isArray(catalog.papers) || !Array.isArray(sources.papers)) {
    throw new ContentSourceError("integrity", "The catalog or provenance file has no paper list.");
  }
  const provenance = new Map<string, PaperProvenance>();
  for (const p of sources.papers as PaperProvenance[]) {
    if (p && typeof p.paper_key === "string") provenance.set(p.paper_key, p);
  }
  return {
    repository,
    commitSha,
    manifestSha256,
    manifest,
    papers: catalog.papers as CatalogPaper[],
    provenance,
    readVerified,
  };
}
