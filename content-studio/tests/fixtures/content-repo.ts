/**
 * A tiny synthetic content repository in the real layout (manifest, catalog,
 * provenance, question file, figures). Placeholder text only: no exam content.
 */
import { createHash } from "node:crypto";
import { deflateSync } from "node:zlib";

export const REPOSITORY = "example-owner/example-content";
export const COMMIT_1 = "1".repeat(40);
export const COMMIT_2 = "2".repeat(40);

function crc32(bytes: Uint8Array): number {
  let c = ~0;
  for (const b of bytes) {
    c ^= b;
    for (let k = 0; k < 8; k++) c = c & 1 ? (c >>> 1) ^ 0xedb88320 : c >>> 1;
  }
  return ~c >>> 0;
}

/** A valid 1-pixel-high PNG whose bytes depend on `seed`. */
export function png(seed: number, width = 4): Uint8Array {
  const chunk = (type: string, data: Uint8Array) => {
    const t = new TextEncoder().encode(type);
    const out = Buffer.alloc(12 + data.length);
    out.writeUInt32BE(data.length, 0);
    out.set(t, 4);
    out.set(data, 8);
    out.writeUInt32BE(crc32(new Uint8Array([...t, ...data])), 8 + data.length);
    return out;
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(1, 4);
  ihdr.set([8, 0, 0, 0, 0], 8);
  const row = Buffer.from([0, ...Array.from({ length: width }, (_, i) => (seed * 31 + i) & 0xff)]);
  return new Uint8Array(Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk("IHDR", ihdr), chunk("IDAT", deflateSync(row)), chunk("IEND", new Uint8Array()),
  ]));
}

export interface FixtureQuestion {
  number: number;
  prompt: string;
  choices: string[];
  correct_choice_index: number | null;
  explanation: string;
  source_page: number;
  [extra: string]: unknown;
}

export function question(n: number, overrides: Partial<FixtureQuestion> = {}): FixtureQuestion {
  return {
    number: n,
    prompt: `Placeholder question number ${n} about an imaginary topic?`,
    choices: [`alpha ${n}`, `beta ${n}`, `gamma ${n}`, `delta ${n}`],
    correct_choice_index: n % 4,
    explanation: `Placeholder explanation ${n}.`,
    source_page: 2,
    ...overrides,
  };
}

export interface RepoOptions {
  questions?: FixtureQuestion[];
  figures?: Record<string, Uint8Array>;
  catalog?: Record<string, unknown>;
  provenance?: Record<string, unknown> | null;
  extraFiles?: Record<string, Uint8Array | string>;
}

const enc = (v: unknown) => new TextEncoder().encode(typeof v === "string" ? v : JSON.stringify(v, null, 1));

/** Files of one commit, with a correct manifest.json. */
export function buildRepo(options: RepoOptions = {}): Record<string, Uint8Array> {
  const questions = options.questions ?? [question(1), question(2, { prompt: "Placeholder question two refers to the figure?" }), question(3)];
  const figures = options.figures ?? { "q02.png": png(2) };
  const numbers = questions.map((q) => q.number);
  const figureNumbers = Object.keys(figures).map((f) => Number(/^q(\d+)\.png$/.exec(f)?.[1])).filter(Number.isFinite).sort((a, b) => a - b);
  const files: Record<string, Uint8Array> = {
    "papers/2016/physics/physics-2016.json": enc({ questions }),
    "papers/2016/physics/build.py": enc("print('placeholder')\n"),
  };
  for (const [name, bytes] of Object.entries(figures)) files[`papers/2016/physics/${name}`] = bytes;
  files["catalog/papers.json"] = enc({
    papers: [{
      paper_key: "2016/physics", year: 2016, folder: "physics", subject_title: "Physics", subject_slug: "physics",
      stream: "natural_science", pack_id: "physics-2016-natural_science", title: "EUEE Physics 2016",
      question_file: "papers/2016/physics/physics-2016.json", question_count: questions.length,
      first_number: Math.min(...numbers), last_number: Math.max(...numbers), figures: figureNumbers,
      figures_withheld: [], published: null, pack_id_collision: null, known_limits: null,
      ...(options.catalog ?? {}),
    }],
  });
  files["provenance/sources.json"] = enc({
    papers: options.provenance === null ? [] : [{
      paper_key: "2016/physics", pack_id: "physics-2016-natural_science", booklet_code: "000",
      source_scans: [{ file: "papers/2016/physics.pdf", sha256: "a".repeat(64), size_bytes: 10, held_in_git: false }],
      reported_origin: "placeholder", origin_verified: false, rights_basis: "public_exam_unverified", known_limits: null,
      ...(options.provenance ?? {}),
    }],
  });
  for (const [path, value] of Object.entries(options.extraFiles ?? {})) files[path] = typeof value === "string" ? enc(value) : value;
  const entries = Object.entries(files).sort(([a], [b]) => a.localeCompare(b)).map(([path, bytes]) => ({
    path, sha256: createHash("sha256").update(bytes).digest("hex"), size_bytes: bytes.byteLength,
  }));
  files["manifest.json"] = enc({ note: "test", file_count: entries.length, total_bytes: entries.reduce((n, e) => n + e.size_bytes, 0), files: entries });
  return files;
}
