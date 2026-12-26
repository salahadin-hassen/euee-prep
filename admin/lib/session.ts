import type { CookieOptions } from "@supabase/ssr";

/**
 * The sign-in lives in cookies the page's scripts cannot read, because only
 * the server ever talks to Supabase. Twelve hours without a visit ends it.
 */
export function sessionCookie(options: CookieOptions = {}): CookieOptions {
  return {
    ...options,
    httpOnly: true,
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production" && !process.env.ADMIN_ALLOW_LOCAL_WRITES,
    path: "/",
    maxAge: options.maxAge === 0 ? 0 : 12 * 3600,
  };
}

export function supabaseEnv(): [string, string] {
  const { SUPABASE_URL: url, SUPABASE_PUBLISHABLE_KEY: key } = process.env;
  if (!url || !key) throw new Error("SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY are required");
  // This site must never hold the key that skips every rule.
  if (key.startsWith("sb_secret_") || roleOf(key) === "service_role") throw new Error("SUPABASE_PUBLISHABLE_KEY holds a secret key");
  return [url, key];
}

function roleOf(key: string): string | null {
  try {
    return JSON.parse(Buffer.from(key.split(".")[1] ?? "", "base64url").toString()).role ?? null;
  } catch {
    return null;
  }
}
