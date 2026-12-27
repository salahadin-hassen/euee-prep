"use client";

import { FormEvent, useState } from "react";
import { useRouter } from "next/navigation";
import { ADMIN_SITE } from "@/lib/admin-site";
import type { SignInStep } from "@/lib/auth/staff";
import { createClient } from "@/lib/supabase/client";

/** A password, then the code of the authenticator linked on the admin site. */
export function LoginForm({ step, next }: { step: Exclude<SignInStep, "done">; next: string }) {
  const router = useRouter();
  const [error, setError] = useState<string | null>(null);
  const [pending, setPending] = useState(false);

  /** Runs one step; [act] returns what went wrong, or null. The server then says which step is next. */
  async function run(act: () => Promise<string | null>) {
    setPending(true);
    setError(null);
    try {
      const problem = await act();
      setError(problem);
      if (!problem) router.refresh();
    } catch {
      setError("Could not sign in just now. Check your connection and try again.");
    } finally {
      setPending(false);
    }
  }

  function password(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    void run(async () => {
      const { error } = await createClient().auth.signInWithPassword({ email: String(form.get("email")), password: String(form.get("password")) });
      if (!error) return null;
      return error.code === "invalid_credentials" || error.status === 400 ? "That email and password do not match." : "Could not sign in just now. Check your connection and try again.";
    });
  }

  function code(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const digits = String(new FormData(event.currentTarget).get("code")).replace(/\s/g, "");
    void run(async () => {
      if (!/^\d{6}$/.test(digits)) return "Enter the 6 digits from your authenticator app.";
      const { auth } = createClient();
      const { data: { user } } = await auth.getUser();
      const factorId = user?.factors?.find((f) => f.status === "verified")?.id;
      if (!factorId) return "Your sign-in ran out. Reload the page.";
      const { error } = await auth.mfa.challengeAndVerify({ factorId, code: digits });
      if (!error) {
        router.push(next);
        return null;
      }
      return error.status === 429 ? "Too many tries. Wait a few minutes." : "That code did not work. Use the newest one.";
    });
  }

  const other = (
    <button className="button plain fit" type="button" disabled={pending} onClick={() => void run(async () => { await createClient().auth.signOut({ scope: "local" }); return null; })}>
      Use another account
    </button>
  );

  return (
    <main className="door">
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img className="mark" src="/ibex.webp" alt="" width={56} height={56} />
      {step === "password" && (
        <>
          <h1>EUEE Prep Studio</h1>
          <form className="form" onSubmit={password}>
            <label>Email<input name="email" type="email" required autoComplete="username" /></label>
            <label>Password<input name="password" type="password" required autoComplete="current-password" /></label>
            {error && <p className="no" role="alert">{error}</p>}
            <button className="button fit" type="submit" disabled={pending}>{pending ? "Signing in…" : "Sign in"}</button>
          </form>
        </>
      )}
      {step === "code" && (
        <>
          <h1>Enter your code</h1>
          <p>Open your authenticator app and type the 6 digits it shows for EUEE Prep admin.</p>
          <form className="form" onSubmit={code}>
            <label>Code<input name="code" inputMode="numeric" autoComplete="one-time-code" maxLength={7} required autoFocus /></label>
            {error && <p className="no" role="alert">{error}</p>}
            <button className="button fit" type="submit" disabled={pending}>{pending ? "Checking…" : "Continue"}</button>
          </form>
          {other}
        </>
      )}
      {step === "set-up" && (
        <>
          <h1>Set up your second step</h1>
          <p>A password is not enough to change papers. Sign in on the <a href={ADMIN_SITE}>admin site</a> once and link your authenticator app there, then come back.</p>
          {error && <p className="no" role="alert">{error}</p>}
          {other}
        </>
      )}
    </main>
  );
}
