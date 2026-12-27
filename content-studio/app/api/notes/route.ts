import { NextResponse } from "next/server";
import { listHeaders } from "@/lib/catalog";
import { hiddenContent } from "@/lib/hidden-content";
import { latestNotes, type NotePackRow } from "@/lib/notes";
import { createServiceClient } from "@/lib/supabase/service";

export const dynamic = "force-dynamic";

/** GET /api/notes: the newest notes of each subject. No links and no text. */
export async function GET() {
  try {
    const supabase = createServiceClient();
    const [{ data, error }, hidden] = await Promise.all([
      supabase.from("note_packs").select("subject_slug, version, size_bytes, unit_count"),
      hiddenContent(supabase),
    ]);
    if (error || !hidden) return NextResponse.json({ error: "Could not load notes" }, { status: 502 });
    return NextResponse.json(
      { notes: latestNotes((data ?? []) as NotePackRow[]).filter((n) => !hidden.has(`notes-${n.subject_slug}`)) },
      { headers: listHeaders(true) },
    );
  } catch {
    return NextResponse.json({ error: "Could not load notes" }, { status: 500 });
  }
}
