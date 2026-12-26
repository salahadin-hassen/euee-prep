import "server-only";
import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";
import { redirect } from "next/navigation";
import { sessionCookie, supabaseEnv } from "./session";

export async function createClient() {
  const store = await cookies();
  return createServerClient(...supabaseEnv(), {
    cookies: {
      getAll: () => store.getAll(),
      setAll(list) {
        try {
          for (const { name, value, options } of list) store.set(name, value, sessionCookie(options));
        } catch {
          // A page cannot write cookies; proxy.ts refreshes them.
        }
      },
    },
  });
}

/** Which sign-in step this person is at. The database asks again on every call. */
export async function signInStep(): Promise<"password" | "set-up" | "code" | "done"> {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return "password";
  const { data } = await supabase.auth.mfa.getAuthenticatorAssuranceLevel();
  if (data?.currentLevel === "aal2") return "done";
  return user.factors?.some((f) => f.status === "verified") ? "code" : "set-up";
}

export class DatabaseError extends Error {}

/** Calls one of the database's admin_* functions as the signed-in person. */
export async function call<T>(name: string, args: Record<string, unknown> = {}): Promise<T> {
  const supabase = await createClient();
  const { data, error } = await supabase.rpc(name, args);
  if (error) {
    if (error.code === "PGRST301" || error.code === "PGRST303") redirect("/sign-in"); // the sign-in ran out
    if (error.code === "42501") redirect("/no-access"); // signed in, but not an administrator
    // A rule in the database that speaks to the administrator (P0001).
    throw new DatabaseError(error.code === "P0001" ? error.message : "The database did not answer. Try again.");
  }
  return data as T;
}
