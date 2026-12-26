import { NextResponse, type NextRequest } from "next/server";
import { createServiceClient } from "@/lib/supabase/service";
import {
  PUBLISHED_PAPERS_BUCKET,
  PUBLISHED_PAPER_SIGNED_URL_TTL_SECONDS,
  parsePublishedPaperQuery,
  type PublishedPaperRow,
} from "@/lib/published-papers";
import { writeBlockedMessage } from "@/lib/deployment-mode";
import { hiddenContent } from "@/lib/hidden-content";
import { latestPerPack } from "@/lib/pack-versioning";
import { catalogEntries, catalogLinkKind } from "@/lib/catalog";
import { paperAccessMode, type PaperTier } from "@/lib/access-control";

/**
 * Student-facing catalog: `GET /api/published-papers?stream=&subject=&year=`.
 *
 * Public read of *published* rows only (the table itself stays RLS-protected;
 * the service role reads on the student app's behalf). Publishing/mutations
 * never happen here — they stay behind the admin-gated studio server action.
 *
 * Links and the trial/paid `access` field follow PAPER_ACCESS_MODE and
 * CATALOG_DOWNLOAD_MODE; see the table in lib/catalog.ts.
 */
export async function GET(request: NextRequest) {
  try {
    // A signed link is the paper itself. Previews share production data and must
    // not hand papers out (the download endpoint refuses there too).
    const kind = catalogLinkKind();
    const blocked = kind === "signed" ? writeBlockedMessage() : null;
    if (blocked) {
      return NextResponse.json({ error: blocked }, { status: 403, headers: { "Cache-Control": "no-store", "X-Studio-Read-Only": "1" } });
    }

    const query = parsePublishedPaperQuery(request.nextUrl.searchParams);
    if (query.error) return NextResponse.json({ error: query.error }, { status: 400 });

    const supabase = createServiceClient();

    let builder = supabase
      .from("published_papers")
      .select("*")
      .order("year", { ascending: false })
      .order("subject_slug", { ascending: true });
    if (query.stream) builder = builder.eq("stream", query.stream);
    if (query.subjectSlug) builder = builder.eq("subject_slug", query.subjectSlug);
    if (query.year) builder = builder.eq("year", query.year);

    const [{ data, error }, hidden] = await Promise.all([builder, hiddenContent(supabase)]);
    if (error || !hidden) {
      return NextResponse.json({ error: "Could not load published papers" }, { status: 502 });
    }

    // Older versions stay stored for the record; students only get the newest.
    const rows = latestPerPack((data ?? []) as unknown as PublishedPaperRow[])
      .filter((row) => !hidden.has(row.pack_id));
    if (rows.length === 0) {
      return NextResponse.json(
        { papers: [] },
        { headers: { "Cache-Control": "public, max-age=60" } },
      );
    }

    let signedUrls: Map<string, string> | undefined;
    if (kind === "signed") {
      const { data: signed, error: signError } = await supabase.storage
        .from(PUBLISHED_PAPERS_BUCKET)
        .createSignedUrls(
          rows.map((row) => row.storage_path),
          PUBLISHED_PAPER_SIGNED_URL_TTL_SECONDS,
        );
      if (signError || !signed) {
        return NextResponse.json({ error: "Could not sign download URLs" }, { status: 502 });
      }
      signedUrls = new Map();
      for (const entry of signed) {
        if (entry.error || !entry.path || !entry.signedUrl) {
          return NextResponse.json({ error: "Could not sign download URLs" }, { status: 502 });
        }
        signedUrls.set(entry.path, entry.signedUrl);
      }
    }

    let tiers: Map<string, PaperTier> | undefined;
    if (paperAccessMode() === "tiered") {
      const { data: tierRows, error: tierError } = await supabase
        .from("paper_access_tiers")
        .select("pack_id, tier")
        .in("pack_id", rows.map((row) => row.pack_id));
      if (tierError) {
        return NextResponse.json({ error: "Could not load published papers" }, { status: 502 });
      }
      tiers = new Map((tierRows ?? []).map((t: { pack_id: string; tier: PaperTier }) => [t.pack_id, t.tier]));
    }

    return NextResponse.json(
      { papers: catalogEntries({ rows, origin: request.nextUrl.origin, signedUrls, tiers }) },
      { headers: { "Cache-Control": "public, max-age=60" } },
    );
  } catch {
    return NextResponse.json({ error: "Could not load published papers" }, { status: 500 });
  }
}
