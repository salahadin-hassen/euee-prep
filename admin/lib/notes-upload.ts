/**
 * Uploads the full notes of one subject (docs/study-notes.md): a ZIP holding
 * notes.json, built in the private content repository. The student server
 * (content-studio/lib/notes.ts) lists the newest version and checks who may
 * download it.
 */
import JSZip from "jszip";

export interface NotePackRow {
  subject_slug: string;
  version: string;
  size_bytes: number;
  unit_count: number;
}

const BUCKET = "published-papers";
const SUBJECT = /^[a-z0-9][a-z0-9-]{0,59}$/;
const VERSION = /^[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}$/;
export const MAX_NOTES_ZIP_BYTES = 900 * 1024;

const notesStoragePath = (subject: string, version: string) => `notes/${subject}/${version}.zip`;

/** By number: 1.10.0 is newer than 1.9.0. */
export function compareVersions(a: string, b: string): number {
  const [x, y] = [a, b].map((v) => v.split(".").map(Number));
  return x[0] - y[0] || x[1] - y[1] || x[2] - y[2];
}

/** Reads an uploaded ZIP. Throws a message for the admin when the app could not show it. */
export async function readNotesZip(bytes: Uint8Array): Promise<NotePackRow> {
  if (bytes.byteLength > MAX_NOTES_ZIP_BYTES) throw new Error("The file is too large for a subject's notes.");
  let doc: Record<string, unknown>;
  try {
    const entry = (await JSZip.loadAsync(bytes)).file("notes.json");
    if (!entry) throw new Error("missing");
    doc = JSON.parse(await entry.async("string"));
  } catch {
    throw new Error("This is not a notes file. Build it with tools/notes.py bundle.");
  }
  if (doc.format !== 1) throw new Error("The app does not know this notes format.");
  if (typeof doc.subject !== "string" || !SUBJECT.test(doc.subject)) throw new Error("The file names no valid subject.");
  if (typeof doc.version !== "string" || !VERSION.test(doc.version)) throw new Error("The file has no valid version.");
  const units = (Array.isArray(doc.grades) ? doc.grades : []).flatMap((g: { units?: unknown }) =>
    Array.isArray(g?.units) ? g.units : [],
  );
  if (units.length === 0) throw new Error("The file has no units.");
  if (units.some((u: { sections?: unknown }) => !Array.isArray(u?.sections) || u.sections.length === 0)) {
    throw new Error("A unit has no text. This looks like the free sample, not the full notes.");
  }
  return { subject_slug: doc.subject, version: doc.version, size_bytes: bytes.byteLength, unit_count: units.length };
}

/**
 * Uploads and lists one version, as the signed-in admin (row-level security
 * checks the role again). A listed version never changes: phones that have it
 * would not fetch it again.
 */
export async function publishNotes(
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  supabase: any,
  bytes: Uint8Array,
  ): Promise<{ error: string } | { published: NotePackRow }> {
  let row: NotePackRow;
  try {
    row = await readNotesZip(bytes);
  } catch (e) {
    return { error: (e as Error).message };
  }

  const { data: existing, error: readError } = await supabase
    .from("note_packs")
    .select("version")
    .eq("subject_slug", row.subject_slug);
  if (readError) return { error: "Could not read the published notes." };
  const latest = (existing ?? []).map((r: { version: string }) => r.version).sort(compareVersions).at(-1);
  if (latest && compareVersions(row.version, latest) <= 0) {
    return { error: `Version ${latest} is already published. Raise the version in notes/catalog.json and build again.` };
  }

  // upsert: a file left by an attempt that failed before it was listed.
  const { error: uploadError } = await supabase.storage
    .from(BUCKET)
    .upload(notesStoragePath(row.subject_slug, row.version), bytes, { contentType: "application/zip", upsert: true });
  if (uploadError) return { error: "Could not upload the notes." };
  const { error: insertError } = await supabase.from("note_packs").insert(row);
  if (insertError) return { error: "The file was uploaded but could not be listed. Try again." };
  return { published: row };
}
