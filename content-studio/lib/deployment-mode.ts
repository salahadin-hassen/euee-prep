/**
 * Read-only mode for every deployment that isn't production
 * (docs/deployment-plan.md, "Read-only previews").
 *
 * Preview deployments run against the production Supabase project, so a
 * preview must never change data. Writes are allowed only when Vercel says
 * this is the production deployment. Everything else — previews, Vercel
 * development builds, a Vercel deployment whose environment is unknown —
 * is read-only, and no environment variable can switch a preview to writable.
 *
 * Enforced on the server in three layers, none of which depend on the UI:
 *   1. proxy.ts refuses every non-GET request (server actions included).
 *   2. Every mutating server action calls assertStudioWritable().
 *   3. Publishing (lib/publish-pack.ts) and the worker routes
 *      (lib/worker/auth.ts) check again.
 *
 * Kept free of Next.js imports so plain Node tests can exercise it.
 */

type Env = Record<string, string | undefined>;

export interface StudioWriteMode {
  writable: boolean;
  /** Where the decision came from, for logs and /api/deployment-mode. */
  environment: "production" | "preview" | "development" | "vercel-unknown" | "local";
  reason: string;
}

export const READ_ONLY_MESSAGE =
  "This copy of the studio is read-only. Changes can only be made on the production studio.";

export function studioWriteMode(env: Env = process.env): StudioWriteMode {
  const vercelEnv = env.VERCEL_ENV;

  if (vercelEnv === "production") {
    if (env.STUDIO_READ_ONLY === "true") {
      return {
        writable: false,
        environment: "production",
        reason: "STUDIO_READ_ONLY=true (emergency switch)",
      };
    }
    return { writable: true, environment: "production", reason: "Vercel production deployment" };
  }
  if (vercelEnv === "preview") {
    return { writable: false, environment: "preview", reason: "Vercel preview deployment" };
  }
  if (vercelEnv === "development") {
    return { writable: false, environment: "development", reason: "Vercel development deployment" };
  }
  if (vercelEnv !== undefined || env.VERCEL === "1") {
    return {
      writable: false,
      environment: "vercel-unknown",
      reason: `On Vercel with an unrecognised VERCEL_ENV (${vercelEnv ?? "unset"})`,
    };
  }
  // Not on Vercel: local development or tests. Read-only unless asked.
  if (env.STUDIO_ALLOW_LOCAL_WRITES === "true") {
    return { writable: true, environment: "local", reason: "STUDIO_ALLOW_LOCAL_WRITES=true" };
  }
  return {
    writable: false,
    environment: "local",
    reason: "Local run without STUDIO_ALLOW_LOCAL_WRITES=true",
  };
}

export class StudioReadOnlyError extends Error {
  constructor(reason: string) {
    super(`${READ_ONLY_MESSAGE} (${reason})`);
    this.name = "StudioReadOnlyError";
  }
}

/** The error message to return when writes are blocked, or null when allowed. */
export function writeBlockedMessage(env: Env = process.env): string | null {
  const mode = studioWriteMode(env);
  return mode.writable ? null : `${READ_ONLY_MESSAGE} (${mode.reason})`;
}

/** Call first in every server action that changes data. Throws when read-only. */
export function assertStudioWritable(env: Env = process.env): void {
  const mode = studioWriteMode(env);
  if (!mode.writable) throw new StudioReadOnlyError(mode.reason);
}

/** Methods that never change anything. */
const SAFE_METHODS = new Set(["GET", "HEAD", "OPTIONS"]);

/**
 * Non-GET paths still allowed in read-only mode. Each must be unable to touch
 * Supabase: the CSP report endpoint only writes a log line.
 */
export const READ_ONLY_ALLOWED_POSTS = new Set(["/api/csp-report"]);

/**
 * For proxy.ts: a 403 response for any request that could change data while
 * read-only, or null to let it through.
 */
export function readOnlyRejection(
  method: string,
  pathname: string,
  env: Env = process.env,
): Response | null {
  const mode = studioWriteMode(env);
  if (mode.writable) return null;
  if (SAFE_METHODS.has(method.toUpperCase())) return null;
  if (READ_ONLY_ALLOWED_POSTS.has(pathname)) return null;
  return new Response(JSON.stringify({ error: READ_ONLY_MESSAGE, reason: mode.reason }), {
    status: 403,
    headers: { "Content-Type": "application/json", "X-Studio-Read-Only": "1" },
  });
}
