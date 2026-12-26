"use client";

import { FormEvent, useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { safeNextPath } from "@/lib/safe-next";

export function LoginForm({ next }: { next: string | null }) {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [pending, setPending] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setPending(true);
    setError(null);
    const { error: signInError } = await createClient().auth.signInWithPassword({ email, password });
    if (signInError) {
      setError(signInError.code === "invalid_credentials" || signInError.status === 400 ? "That email and password do not match." : "Could not sign in just now. Check your connection and try again.");
      setPending(false);
      return;
    }
    router.push(safeNextPath(next));
    router.refresh();
  }

  return (
    <main className="door">
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img className="mark" src="/ibex.webp" alt="" width={56} height={56} />
      <h1>EUEE Prep Studio</h1>
      <form className="form" onSubmit={submit}>
        <label>Email<input type="email" value={email} onChange={(e) => setEmail(e.target.value)} required autoComplete="username" /></label>
        <label>Password<input type="password" value={password} onChange={(e) => setPassword(e.target.value)} required autoComplete="current-password" /></label>
        {error && <p className="no" role="alert">{error}</p>}
        <button className="button fit" type="submit" disabled={pending}>{pending ? "Signing in…" : "Sign in"}</button>
      </form>
    </main>
  );
}
