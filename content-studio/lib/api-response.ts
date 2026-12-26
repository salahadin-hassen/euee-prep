import { NextResponse } from "next/server";

/** Every account and purchase response is per-user: never cache it. */
export function respond(result: { status: number; body: Record<string, unknown> }) {
  return NextResponse.json(result.body, { status: result.status, headers: { "Cache-Control": "no-store" } });
}

export function refused(message: string) {
  return NextResponse.json({ error: message }, { status: 403, headers: { "Cache-Control": "no-store", "X-Studio-Read-Only": "1" } });
}

export function failed() {
  return NextResponse.json({ error: "Something went wrong. Try again." }, { status: 500, headers: { "Cache-Control": "no-store" } });
}

/** Parses a JSON body; null when it is not JSON or is too large. */
export async function jsonBody(request: Request, maxBytes = 4096): Promise<unknown> {
  const text = await request.text();
  if (text.length > maxBytes) return null;
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}
