import { redirect } from "next/navigation";
import { isAdminRole, type AppRole } from "@/lib/auth/roles";
import { latestNotes, type NotePackRow } from "@/lib/notes";
import { createClient } from "@/lib/supabase/server";
import { uploadNotes } from "./actions";

export const dynamic = "force-dynamic";

export default async function NotesPage({ searchParams }: { searchParams: Promise<{ ok?: string; error?: string }> }) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (!profile || !isAdminRole(profile.role as AppRole)) redirect("/projects");

  const params = await searchParams;
  const { data, error } = await supabase
    .from("note_packs")
    .select("subject_slug, version, size_bytes, unit_count")
    .order("subject_slug");
  const notes = latestNotes((data ?? []) as NotePackRow[]);

  return (
    <main className="content">
      <h1>Notes</h1>
      <p className="lede">
        One file per subject, for students who have paid. The free units are inside the app and are not uploaded here.
      </p>
      {params.ok && <p className="success" role="status">{params.ok}</p>}
      {params.error && <p className="error" role="alert">{params.error}</p>}
      <section className="panel" aria-labelledby="notes-upload">
        <h2 id="notes-upload">Publish a subject</h2>
        <form action={uploadNotes} className="grid" style={{ gap: 12 }}>
          <label>
            Notes file (.zip)
            <input type="file" name="file" accept=".zip,application/zip" required />
          </label>
          <label>
            <input type="checkbox" name="checked" value="yes" required /> A subject teacher has checked these notes
          </label>
          <button className="button" type="submit">Publish to students</button>
        </form>
      </section>
      <h2>Published</h2>
      {error ? (
        <p className="error">Could not load the notes: {error.message}</p>
      ) : notes.length === 0 ? (
        <p className="empty">No notes yet.</p>
      ) : (
        <ul>
          {notes.map((n) => (
            <li key={n.subject_slug}>
              {n.subject_slug}: version {n.version}, {n.unit_count} units, {Math.ceil(n.size_bytes / 1024)} KB
            </li>
          ))}
        </ul>
      )}
    </main>
  );
}
