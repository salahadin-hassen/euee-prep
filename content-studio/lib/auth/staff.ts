import type { SupabaseClient } from "@supabase/supabase-js";
import { isAdminRole, type AppRole } from "./roles.ts";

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
  return { userId: user.id, error: null };
}
