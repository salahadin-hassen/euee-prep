/**
 * Study notes: one paid download per subject (docs/study-notes.md).
 *
 * The free units ship inside the app. The full notes of a subject are a ZIP
 * holding `notes.json`, built in the private content repository and uploaded
 * by an admin. `GET /api/notes` lists the newest version of each subject;
 * `GET /api/notes/{subject}/{version}/download` checks the lifetime
 * entitlement and redirects to a 60-second signed URL, like paid papers.
 *
 * Notes are always paid, whatever PAPER_ACCESS_MODE says.
 */
import JSZip from "jszip";
import { authorizePaid, type AccessDeps } from "./access-control.ts";
import { writeBlockedMessage } from "./deployment-mode.ts";
import { comparePackVersions, latestPackVersion } from "./pack-versioning.ts";
import {
  DOWNLOAD_REDIRECT_TTL_SECONDS,
  clientIp,
  installIdFrom,
  pseudonym,
  type DownloadDeps,
  type DownloadResponse,
} from "./paper-download.ts";
import { PUBLISHED_PAPERS_BUCKET } from "./published-papers.ts";

type Env = Record<string, string | undefined>;

export interface NotePackRow {
  subject_slug: string;
  version: string;
  size_bytes: number;
  unit_count: number;
}

const SUBJECT = /^[a-z0-9][a-z0-9-]{0,59}$/;
const VERSION = /^[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}$/;
export const MAX_NOTES_ZIP_BYTES = 900 * 1024;

export function notesStoragePath(subject: string, version: string): string {
  return `notes/${subject}/${version}.zip`;
}

/** The newest version of each subject. */
export function latestNotes<T extends { subject_slug: string; version: string }>(rows: readonly T[]): T[] {
  const latest = new Map<string, T>();
  for (const row of rows) {
    const seen = latest.get(row.subject_slug);
    if (!seen || comparePackVersions(row.version, seen.version) > 0) latest.set(row.subject_slug, row);
  }
  return [...latest.values()];
}

export type NotesDownloadDeps = Pick<DownloadDeps, "recordDownload" | "signUrl" | "warn"> & {
  findNotes(subject: string, version: string): Promise<{ found: boolean; error?: boolean }>;
  access: Pick<AccessDeps, "resolveUser" | "hasEntitlement">;
};

const NO_STORE = { "Cache-Control": "no-store" };

function json(status: number, body: Record<string, unknown>, extra: Record<string, string> = {}): DownloadResponse {
  return { status, headers: { ...NO_STORE, ...extra }, body };
}

/** Same order of checks as handlePaperDownload, and the same limits and log. */
export async function handleNotesDownload(
  subject: string,
  version: string,
  headers: Headers,
  deps: NotesDownloadDeps,
  env: Env = process.env,
): Promise<DownloadResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return json(403, { error: blocked }, { "X-Studio-Read-Only": "1" });
  if (!SUBJECT.test(subject) || !VERSION.test(version)) return json(400, { error: "Invalid subject or version." });

  const decision = await authorizePaid(headers, deps.access, "these notes");
  if (!decision.allowed) return json(decision.status, { error: decision.error, reason: decision.reason });

  const notes = await deps.findNotes(subject, version);
  if (notes.error) return json(502, { error: "Could not load the notes." });
  if (!notes.found) return json(404, { error: "These notes are not available." });

  const installId = installIdFrom(headers);
  const verdict = await deps.recordDownload({
    packId: `notes-${subject}`,
    version,
    clientHash: pseudonym("ip", clientIp(headers), env),
    installHash: installId ? pseudonym("install", installId, env) : null,
  });
  if ("error" in verdict) {
    deps.warn(`download limiter unavailable; served notes-${subject}@${version} unlogged`);
  } else if (!verdict.allowed) {
    return json(
      429,
      { error: "Too many downloads right now. Try again in a few minutes.", reason: verdict.reason },
      { "Retry-After": verdict.reason === "install_day" ? "3600" : "600" },
    );
  }

  const url = await deps.signUrl(notesStoragePath(subject, version), DOWNLOAD_REDIRECT_TTL_SECONDS);
  if (!url) return json(502, { error: "Could not prepare the download." });
  return { status: 302, headers: { ...NO_STORE, Location: url }, body: null };
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function supabaseFindNotes(supabase: any): NotesDownloadDeps["findNotes"] {
  return async (subject, version) => {
    const { data, error } = await supabase
      .from("note_packs")
      .select("version")
      .eq("subject_slug", subject)
      .eq("version", version)
      .maybeSingle();
    return error ? { found: false, error: true } : { found: Boolean(data) };
  };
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
  env: Env = process.env,
): Promise<{ error: string } | { published: NotePackRow }> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return { error: blocked };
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
  const latest = latestPackVersion((existing ?? []).map((r: { version: string }) => r.version));
  if (latest && comparePackVersions(row.version, latest) <= 0) {
    return { error: `Version ${latest} is already published. Raise the version in notes/catalog.json and build again.` };
  }

  // upsert: a file left by an attempt that failed before it was listed.
  const { error: uploadError } = await supabase.storage
    .from(PUBLISHED_PAPERS_BUCKET)
    .upload(notesStoragePath(row.subject_slug, row.version), bytes, { contentType: "application/zip", upsert: true });
  if (uploadError) return { error: "Could not upload the notes." };
  const { error: insertError } = await supabase.from("note_packs").insert(row);
  if (insertError) return { error: "The file was uploaded but could not be listed. Try again." };
  return { published: row };
}
