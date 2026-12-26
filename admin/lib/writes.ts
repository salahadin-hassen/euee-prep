/**
 * Only the production deployment may change anything. A preview runs unreviewed
 * code against the same database, so there every POST is refused, sign-in
 * included. A local run needs ADMIN_ALLOW_LOCAL_WRITES=true.
 */
export function writesAllowed(env: Record<string, string | undefined> = process.env): boolean {
  if (env.VERCEL || env.VERCEL_ENV) return env.VERCEL_ENV === "production";
  return env.ADMIN_ALLOW_LOCAL_WRITES === "true";
}
