import { NextResponse } from "next/server";
import { studioWriteMode } from "@/lib/deployment-mode";

// Evaluated per request, never cached at build time.
export const dynamic = "force-dynamic";

/**
 * GET /api/deployment-mode → { writable, environment, reason }.
 * Lets anyone confirm a preview is read-only and production is writable
 * (docs/deployment-plan.md). Holds no secrets.
 */
export function GET() {
  return NextResponse.json(studioWriteMode(), {
    headers: { "Cache-Control": "no-store" },
  });
}
