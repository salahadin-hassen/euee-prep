import { NextResponse, after, type NextRequest } from "next/server";
import { fastStorage } from "@/lib/fast-storage";
import { createServiceClient } from "@/lib/supabase/service";
import { handlePaperDownload, supabaseDownloadDeps, supabaseOriginal } from "@/lib/paper-download";

export const dynamic = "force-dynamic";

/**
 * GET /api/papers/{packId}/{version}/download → 302 to a 60-second signed URL.
 * Logged and rate limited; see lib/paper-download.ts. No account needed.
 */
export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ packId: string; version: string }> },
) {
  try {
    const { packId, version } = await params;
    const supabase = createServiceClient();
    const deps = supabaseDownloadDeps(supabase);
    const result = await handlePaperDownload(
      packId,
      version,
      request.headers,
      { ...deps, fast: fastStorage({ original: supabaseOriginal(supabase), later: after, warn: deps.warn }) },
    );
    if (result.status === 302) {
      return new NextResponse(null, { status: 302, headers: result.headers });
    }
    return NextResponse.json(result.body, { status: result.status, headers: result.headers });
  } catch {
    return NextResponse.json(
      { error: "Could not prepare the download." },
      { status: 500, headers: { "Cache-Control": "no-store" } },
    );
  }
}
