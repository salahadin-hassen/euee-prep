import type { SupabaseClient } from "@supabase/supabase-js";
import { isAdminRole, type AppRole } from "./roles.ts";

export type SignInStep = "password" | "set-up" | "code" | "done";

/** Which sign-in step this person is at. The database asks again on every call. */
export async function signInStep(supabase: Pick<SupabaseClient, "auth">): Promise<SignInStep> {
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return "password";
  const { data } = await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
  if (data?.currentLevel === "aal2") return "done";
  return user.factors?.some((f) => f.status === "verified") ? "code" : "set-up";
}

/**
 * The check every admin-only server action makes before it does anything.
 * The database rules check again; this gives a clear message first. A role
 * that could not be read is refused, never assumed.
 */
export async function requireAdmin(
  supabase: Pick<SupabaseClient, "auth" | "from">,
  what: string,
): Promise<{ userId: string; error: null } | { userId: null; error: string }> {
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return { userId: null, error: "You must be signed in." };
  const { data: profile, error } = await supabase.from("profiles").select("role").eq("id", user.id).maybeSingle();
  if (error) return { userId: null, error: "Your role could not be checked. Try again." };
  if (!profile || !isAdminRole(profile.role as AppRole)) return { userId: null, error: `Only admins can ${what}.` };
  const { data: level } = await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
  if (level?.currentLevel !== "aal2") return { userId: null, error: "Enter the code from your authenticator app first. Sign out and in again." };
  return { userId: user.id, error: null };
}
