/**
 * Paper access: free trial papers and paid papers behind the lifetime unlock
 * (docs/access-control.md).
 *
 * PAPER_ACCESS_MODE:
 *   - unset / anything else → "open": every paper downloads as today. Nothing
 *     here reads the new tables, so this code can ship before the migration.
 *   - "tiered" → the catalog marks each paper trial or paid, every download goes
 *     through /api/papers/.../download, and paid papers need a signed-in
 *     account holding the all_papers_lifetime entitlement. Requires migration
 *     20261223000000 and 20261222000003.
 *
 * The server decides. The app only displays what the catalog says; changing
 * the app cannot change a paper's tier or skip the entitlement check.
 */

export type PaperAccessMode = "open" | "tiered";
export type PaperTier = "trial" | "paid";
export const LIFETIME_PRODUCT_ID = "all_papers_lifetime";

type Env = Record<string, string | undefined>;

export function paperAccessMode(env: Env = process.env): PaperAccessMode {
  return env.PAPER_ACCESS_MODE === "tiered" ? "tiered" : "open";
}

/** `Authorization: Bearer <token>` → token, or null. */
export function bearerToken(headers: Headers): string | null {
  const raw = headers.get("authorization");
  if (!raw) return null;
  const match = /^Bearer\s+([A-Za-z0-9._~+/=-]{20,4096})$/.exec(raw.trim());
  return match ? match[1] : null;
}

/** A user the server has verified from an access token. */
export interface VerifiedUser {
  id: string;
  email: string | null;
  isStudent: boolean;
}

export const AUTH_UNAVAILABLE = "Sign-in is not answering right now. Try again in a minute.";

/**
 * True when Supabase Auth could not answer (no connection, too busy, broken),
 * as opposed to refusing the token or code. Telling a student to sign in again
 * because of a hiccup would cost them a working session.
 */
export function isTemporaryAuthError(error: { status?: number; name?: string } | null | undefined): boolean {
  if (!error) return false;
  return !error.status || error.status === 429 || error.status >= 500;
}

/** Supabase-backed lookups; injectable for tests. */
export interface AccessDeps {
  /** Tier of a paper; unknown papers are paid. */
  paperTier(packId: string): Promise<PaperTier | { error: true }>;
  /** Verifies the token with Supabase Auth; null when invalid or expired, an error when Auth could not say. */
  resolveUser(token: string): Promise<VerifiedUser | null | { error: true }>;
  hasEntitlement(userId: string): Promise<boolean | { error: true }>;
}

export type AccessDecision =
  | { allowed: true; tier: PaperTier; userId: string | null }
  | { allowed: false; status: 401 | 403 | 502 | 503; error: string; reason: string };

/**
 * Decides whether this request may download [packId]. Fails closed: a lookup
 * error denies a paid paper rather than serving it.
 */
export async function authorizePaper(
  packId: string,
  headers: Headers,
  deps: AccessDeps,
): Promise<AccessDecision> {
  // A phone sends its sign-in only with paid papers, so check both at once.
  const signedIn = bearerToken(headers) !== null;
  const [tier, early] = await Promise.all([
    deps.paperTier(packId),
    signedIn ? authorizePaid(headers, deps, "this paper") : null,
  ]);
  if (typeof tier !== "string") {
    return { allowed: false, status: 502, error: "Could not check access to this paper.", reason: "tier_lookup" };
  }
  if (tier === "trial") return { allowed: true, tier, userId: null };

  return early ?? authorizePaid(headers, deps, "this paper");
}

/** Paid content: a verified account holding the lifetime entitlement. */
export async function authorizePaid(
  headers: Headers,
  deps: Pick<AccessDeps, "resolveUser" | "hasEntitlement">,
  what: string,
): Promise<AccessDecision> {
  const token = bearerToken(headers);
  if (!token) {
    return { allowed: false, status: 401, error: `Sign in to download ${what}.`, reason: "signin_required" };
  }
  const user = await deps.resolveUser(token);
  if (!user) {
    return { allowed: false, status: 401, error: "Your sign-in has expired. Sign in again.", reason: "invalid_token" };
  }
  if ("error" in user) {
    return { allowed: false, status: 503, error: AUTH_UNAVAILABLE, reason: "auth_unavailable" };
  }
  if (!user.isStudent) {
    return { allowed: false, status: 403, error: `Use a student account to download ${what}.`, reason: "not_entitled" };
  }
  const entitled = await deps.hasEntitlement(user.id);
  if (typeof entitled !== "boolean") {
    return { allowed: false, status: 502, error: `Could not check access to ${what}.`, reason: "entitlement_lookup" };
  }
  if (!entitled) {
    return { allowed: false, status: 403, error: `Unlock everything to download ${what}.`, reason: "not_entitled" };
  }
  return { allowed: true, tier: "paid", userId: user.id };
}

/** Real dependencies over a service-role Supabase client. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function supabaseAccessDeps(supabase: any): AccessDeps {
  return {
    async paperTier(packId) {
      const { data, error } = await supabase.rpc("paper_tier", { p_pack_id: packId });
      if (error || (data !== "trial" && data !== "paid")) return { error: true };
      return data;
    },
    async resolveUser(token) {
      const { data, error } = await supabase.auth.getUser(token);
      if (error) return isTemporaryAuthError(error) ? { error: true } : null;
      if (!data?.user) return null;
      return {
        id: data.user.id,
        email: data.user.email ?? null,
        isStudent: data.user.app_metadata?.account_type === "student",
      };
    },
    async hasEntitlement(userId) {
      const { data, error } = await supabase.rpc("has_entitlement", {
        p_user_id: userId,
        p_product_id: LIFETIME_PRODUCT_ID,
      });
      if (error || typeof data !== "boolean") return { error: true };
      return data;
    },
  };
}
