import { NextResponse, type NextRequest } from "next/server";

const MAX_BYTES = 8 * 1024;

/**
 * Receives Content-Security-Policy violation reports and writes one short line
 * per report to the server log (Vercel → Logs). Paths only: query strings can
 * carry signed-URL tokens, so they are dropped.
 */
export async function POST(request: NextRequest) {
  try {
    const text = await request.text();
    if (text.length > MAX_BYTES) return new NextResponse(null, { status: 413 });
    const parsed = JSON.parse(text) as unknown;
    const reports = Array.isArray(parsed) ? parsed : [parsed];
    for (const entry of reports.slice(0, 10)) {
      const r = (entry as Record<string, Record<string, unknown>>)?.["csp-report"]
        ?? (entry as Record<string, Record<string, unknown>>)?.body
        ?? {};
      const strip = (v: unknown) => (typeof v === "string" ? v.split("?")[0].slice(0, 200) : "");
      console.warn(
        "[csp-report]",
        JSON.stringify({
          directive: strip(r["effective-directive"] ?? r["violated-directive"] ?? r.effectiveDirective),
          blocked: strip(r["blocked-uri"] ?? r.blockedURL),
          page: strip(r["document-uri"] ?? r.documentURL),
          source: strip(r["source-file"] ?? r.sourceFile),
        }),
      );
    }
  } catch {
    // Malformed reports are ignored.
  }
  return new NextResponse(null, { status: 204 });
}
