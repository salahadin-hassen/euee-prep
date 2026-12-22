/**
 * Where to go after signing in, from an untrusted ?next= value (SEC-1).
 * Only a path on this site is accepted; anything else (another host,
 * "//host", "/\host", "javascript:", control characters) goes to the default,
 * so a crafted sign-in link cannot send staff to a look-alike site.
 */
export function safeNextPath(raw: string | null | undefined, fallback = "/projects"): string {
  if (!raw || raw.length > 2048) return fallback;
  if (!raw.startsWith("/") || raw.startsWith("//") || raw.startsWith("/\\")) return fallback;
  if (/[\u0000-\u001f\u007f\\]/.test(raw)) return fallback;
  try {
    const base = "https://studio.invalid";
    const url = new URL(raw, base);
    if (url.origin !== base) return fallback;
    return url.pathname + url.search + url.hash;
  } catch {
    return fallback;
  }
}
