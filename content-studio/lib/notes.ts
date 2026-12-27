/**
 * Study notes: one paid download per subject (docs/study-notes.md).
 *
 * The free units ship inside the app. The full notes of a subject are a ZIP
 * holding `notes.json`, built in the private content repository and uploaded
 * on the admin site (admin/lib/notes-upload.ts). `GET /api/notes` lists the newest version of each subject;
 * `GET /api/notes/{subject}/{version}/download` checks the lifetime
 * entitlement and redirects to a 60-second signed URL, like paid papers.
 *
 * Notes are always paid, whatever PAPER_ACCESS_MODE says.
 */
import { authorizePaid, type AccessDeps } from "./access-control.ts";
import { writeBlockedMessage } from "./deployment-mode.ts";
import { comparePackVersions } from "./pack-versioning.ts";
import {
  clientIp,
  downloadLink,
  installIdFrom,
  pseudonym,
  type DownloadDeps,
  type DownloadResponse,
} from "./paper-download.ts";
import { hiddenContent } from "./hidden-content.ts";

type Env = Record<string, string | undefined>;

export interface NotePackRow {
  subject_slug: string;
  version: string;
  size_bytes: number;
  unit_count: number;
}

const SUBJECT = /^[a-z0-9][a-z0-9-]{0,59}$/;
const VERSION = /^[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}$/;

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

export type NotesDownloadDeps = Pick<DownloadDeps, "recordDownload" | "signUrl" | "fast" | "warn"> & {
  findNotes(subject: string, version: string): Promise<{ found: boolean; error?: boolean; sizeBytes?: number }>;
  access: Pick<AccessDeps, "resolveUser" | "hasEntitlement" | "holdsPhone">;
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

  const url = await downloadLink(deps, notesStoragePath(subject, version), notes.sizeBytes, headers);
  if (!url) return json(502, { error: "Could not prepare the download." });
  return { status: 302, headers: { ...NO_STORE, Location: url }, body: null };
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function supabaseFindNotes(supabase: any): NotesDownloadDeps["findNotes"] {
  return async (subject, version) => {
    const [{ data, error }, hidden] = await Promise.all([
      supabase
        .from("note_packs")
        .select("size_bytes")
        .eq("subject_slug", subject)
        .eq("version", version)
        .maybeSingle(),
      hiddenContent(supabase),
    ]);
    if (error || !hidden) return { found: false, error: true };
    return data && !hidden.has(`notes-${subject}`) ? { found: true, sizeBytes: data.size_bytes } : { found: false };
  };
}
