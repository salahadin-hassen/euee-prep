/**
 * Pack versioning (docs/content-versioning.md).
 *
 * A paper keeps its `pack_id` for life. Each publish whose content differs
 * from the newest published version gets the next patch version; publishing
 * unchanged content reuses that version, so students are not offered an
 * "update" that changes nothing. Question ids inside a pack
 * (`<pack_id>-q<n>`) stay the same across versions, which is how the app
 * carries answers and saved questions over to the new version.
 */
import { createHash } from "node:crypto";
import JSZip from "jszip";

const SEMVER = /^(\d+)\.(\d+)\.(\d+)$/;

export const FIRST_PACK_VERSION = "1.0.0";

export function parsePackVersion(version: string): [number, number, number] {
  const match = SEMVER.exec(version);
  if (!match) throw new Error(`Invalid pack version "${version}". Expected MAJOR.MINOR.PATCH.`);
  return [Number(match[1]), Number(match[2]), Number(match[3])];
}

export function comparePackVersions(a: string, b: string): number {
  const pa = parsePackVersion(a);
  const pb = parsePackVersion(b);
  for (let i = 0; i < 3; i++) {
    if (pa[i] !== pb[i]) return pa[i] - pb[i];
  }
  return 0;
}

/** The newest version in a list, or null for an empty list. */
export function latestPackVersion(versions: readonly string[]): string | null {
  let latest: string | null = null;
  for (const v of versions) {
    if (latest === null || comparePackVersions(v, latest) > 0) latest = v;
  }
  return latest;
}

/** Fields that change on every build and say nothing about the content. */
const VOLATILE_FIELDS = new Set(["generated_at", "pack_version", "checksum"]);

function canonical(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(canonical);
  if (value && typeof value === "object") {
    const out: Record<string, unknown> = {};
    for (const key of Object.keys(value as Record<string, unknown>).sort()) {
      out[key] = canonical((value as Record<string, unknown>)[key]);
    }
    return out;
  }
  return value;
}

/** SHA-256 over everything a student sees in the pack. */
export function packContentFingerprint(pack: Record<string, unknown>): string {
  const content: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(pack)) {
    if (!VOLATILE_FIELDS.has(key)) content[key] = value;
  }
  return createHash("sha256").update(JSON.stringify(canonical(content))).digest("hex");
}

export interface PreviousPack {
  version: string;
  /** Fingerprint of the published content, or null when it could not be read. */
  fingerprint: string | null;
}

export interface VersionDecision {
  version: string;
  /** True when the content matches the newest published version. */
  unchanged: boolean;
}

/**
 * Decide the version for a new publish. Unreadable previous content counts as
 * changed: a needless patch bump is harmless, overwriting a published
 * version's ZIP with different content is not.
 */
export function nextPackVersion(
  previous: PreviousPack | null,
  fingerprint: string,
): VersionDecision {
  if (!previous) return { version: FIRST_PACK_VERSION, unchanged: false };
  if (previous.fingerprint === fingerprint) {
    return { version: previous.version, unchanged: true };
  }
  const [major, minor, patch] = parsePackVersion(previous.version);
  return { version: `${major}.${minor}.${patch + 1}`, unchanged: false };
}

/** Read the pack JSON back out of a published ZIP. */
export async function readPackZip(
  bytes: ArrayBuffer | Uint8Array,
  filename: string,
): Promise<Record<string, unknown>> {
  const zip = await JSZip.loadAsync(bytes);
  const entry = zip.file(filename);
  if (!entry) throw new Error(`Pack ZIP has no ${filename}.`);
  return JSON.parse(await entry.async("string")) as Record<string, unknown>;
}

/** Keep only the newest version of each pack, preserving the input order. */
export function latestPerPack<T extends { pack_id: string; pack_version: string }>(
  rows: readonly T[],
): T[] {
  const best = new Map<string, T>();
  for (const row of rows) {
    const current = best.get(row.pack_id);
    if (!current || comparePackVersions(row.pack_version, current.pack_version) > 0) {
      best.set(row.pack_id, row);
    }
  }
  return rows.filter((row) => best.get(row.pack_id) === row);
}
