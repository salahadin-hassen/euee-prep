import { redirect } from "next/navigation";
import { signInStep } from "@/lib/auth/staff";
import { safeNextPath } from "@/lib/safe-next";
import { createClient } from "@/lib/supabase/server";
import { LoginForm } from "./login-form";

export const metadata = { title: "Sign in" };

export default async function LoginPage({ searchParams }: { searchParams: Promise<{ next?: string | string[] }> }) {
  const { next } = await searchParams;
  const to = safeNextPath(typeof next === "string" ? next : null);
  const step = await signInStep(await createClient());
  if (step === "done") redirect(to);
  return <LoginForm step={step} next={to} />;
}
