import { NextResponse, after, type NextRequest } from "next/server";
import { fastStorage } from "@/lib/fast-storage";
import { supabaseAccessDeps } from "@/lib/access-control";
import { handleNotesDownload, supabaseFindNotes } from "@/lib/notes";
import { supabaseDownloadDeps, supabaseOriginal } from "@/lib/paper-download";
import { createServiceClient } from "@/lib/supabase/service";

export const dynamic = "force-dynamic";

/** Entitled students get a 302 to a 60-second signed URL; see lib/notes.ts. */
export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ subject: string; version: string }> },
) {
  try {
    const { subject, version } = await params;
    const supabase = createServiceClient();
    const deps = supabaseDownloadDeps(supabase);
    const result = await handleNotesDownload(subject, version, request.headers, {
      ...deps,
      fast: fastStorage({ original: supabaseOriginal(supabase), later: after, warn: deps.warn }),
      findNotes: supabaseFindNotes(supabase),
      access: supabaseAccessDeps(supabase),
    });
    if (result.status === 302) return new NextResponse(null, { status: 302, headers: result.headers });
    return NextResponse.json(result.body, { status: result.status, headers: result.headers });
  } catch {
    return NextResponse.json(
      { error: "Could not prepare the download." },
      { status: 500, headers: { "Cache-Control": "no-store" } },
    );
  }
}
