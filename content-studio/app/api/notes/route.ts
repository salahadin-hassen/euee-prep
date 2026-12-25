import { NextResponse } from "next/server";
import { latestNotes, type NotePackRow } from "@/lib/notes";
import { createServiceClient } from "@/lib/supabase/service";

export const dynamic = "force-dynamic";

/** GET /api/notes: the newest notes of each subject. No links and no text. */
export async function GET() {
  try {
    const { data, error } = await createServiceClient()
      .from("note_packs")
      .select("subject_slug, version, size_bytes, unit_count");
    if (error) return NextResponse.json({ error: "Could not load notes" }, { status: 502 });
    return NextResponse.json(
      { notes: latestNotes((data ?? []) as NotePackRow[]) },
      { headers: { "Cache-Control": "public, max-age=60" } },
    );
  } catch {
    return NextResponse.json({ error: "Could not load notes" }, { status: 500 });
  }
}
