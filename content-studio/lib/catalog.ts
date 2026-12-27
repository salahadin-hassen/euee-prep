/**
 * What the public catalog (GET /api/published-papers) returns for each paper.
 *
 * | PAPER_ACCESS_MODE | CATALOG_DOWNLOAD_MODE | download_url                       | access field |
 * |-------------------|-----------------------|------------------------------------|--------------|
 * | open (default)    | signed (default)      | 1-hour signed Storage URL (today)  | absent       |
 * | open              | controlled            | /api/papers/{id}/{version}/download | absent       |
 * | tiered            | (ignored)             | /api/papers/{id}/{version}/download | trial / paid |
 *
 * In tiered mode no paper, trial or paid, gets a signed URL in the catalog:
 * every download is authorised, limited and logged by the download endpoint.
 * The catalog itself holds metadata only (titles, counts, versions); never
 * questions or answers.
 */

import { paperAccessMode, type PaperTier } from "./access-control.ts";
import { catalogDownloadMode, paperDownloadPath } from "./paper-download.ts";
import { serializePublishedPaper, type PublishedPaperRow } from "./published-papers.ts";

type Env = Record<string, string | undefined>;

/** How the route must build download links for this request. */
export function catalogLinkKind(env: Env = process.env): "signed" | "controlled" {
  if (paperAccessMode(env) === "tiered") return "controlled";
  return catalogDownloadMode(env);
}

/**
 * Lists are the same for every student, so Vercel keeps them for five minutes
 * and refreshes them in the background: opening the app costs no database read.
 * A list with signed links in it is never shared, because the links expire.
 */
export function listHeaders(shared: boolean): Record<string, string> {
  return {
    "Cache-Control": "public, max-age=60",
    ...(shared ? { "Vercel-CDN-Cache-Control": "max-age=300, stale-while-revalidate=600" } : {}),
  };
}

/**
 * Catalog entries. [signedUrls] is used only for "signed" links; [tiers] only
 * in tiered mode, where a paper missing from it is paid.
 */
export function catalogEntries(args: {
  rows: PublishedPaperRow[];
  origin: string;
  env?: Env;
  signedUrls?: Map<string, string>;
  tiers?: Map<string, PaperTier>;
}): Record<string, unknown>[] {
  const env = args.env ?? process.env;
  const kind = catalogLinkKind(env);
  const tiered = paperAccessMode(env) === "tiered";
  return args.rows.map((row) => {
    let url: string;
    if (kind === "controlled") {
      url = args.origin + paperDownloadPath(row.pack_id, row.pack_version);
    } else {
      const signed = args.signedUrls?.get(row.storage_path);
      if (!signed) throw new Error(`Missing signed URL for ${row.storage_path}`);
      url = signed;
    }
    const entry = serializePublishedPaper(row, url);
    if (tiered) entry.access = args.tiers?.get(row.pack_id) ?? "paid";
    return entry;
  });
}
