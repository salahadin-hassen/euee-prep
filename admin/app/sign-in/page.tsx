import { redirect } from "next/navigation";
import { checkCode, signIn, signOut } from "@/app/actions";
import { ActionForm } from "@/components/forms";
import { signInStep } from "@/lib/supabase";
import { SetUpCode } from "./set-up";

export const metadata = { title: "Sign in" };

export default async function SignIn() {
  const step = await signInStep();
  if (step === "done") redirect("/");
  if (step === "password") {
    return (
      <main className="door">
        <h1>EUEE Prep admin</h1>
        <ActionForm action={signIn} button="Sign in" busy="Signing in" key="password">
          <label>Email<input name="email" type="email" autoComplete="username" required /></label>
          <label>Password<input name="password" type="password" autoComplete="current-password" required /></label>
        </ActionForm>
      </main>
    );
  }
  return (
    <main className="door">
      <h1>{step === "code" ? "Enter your code" : "Set up your second step"}</h1>
      {step === "code" ? (
        <>
          <p>Open your authenticator app and type the 6 digits it shows for EUEE Prep admin.</p>
          <ActionForm action={checkCode} button="Continue" busy="Checking" key="code">
            <label>Code<input name="code" inputMode="numeric" autoComplete="one-time-code" maxLength={7} required autoFocus /></label>
          </ActionForm>
        </>
      ) : <SetUpCode />}
      <form action={signOut}><button className="button plain">Use another account</button></form>
    </main>
  );
}
