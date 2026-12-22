import { createClient as createSupabaseClient } from "@supabase/supabase-js";

/** Publishable-key client with no stored session, for server-side auth calls made on a student's behalf. */
export function createPublicClient() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
  if (!url || !key) throw new Error("Supabase configuration is missing");
  return createSupabaseClient(url, key, { auth: { autoRefreshToken: false, persistSession: false } });
}
