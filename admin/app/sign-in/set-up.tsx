"use client";

import { useState, useTransition } from "react";
import { checkCode, startSetUp, type SetUp } from "@/app/actions";
import { ActionForm } from "@/components/forms";

/** Links an authenticator app, once per administrator. */
export function SetUpCode() {
  const [setUp, setSetUp] = useState<SetUp | null>(null);
  const [failed, setFailed] = useState(false);
  const [pending, start] = useTransition();

  if (!setUp) {
    return (
      <>
        <p>This site handles money, so a password is not enough. You need an authenticator app on your phone, such as Google Authenticator.</p>
        <button className="button" disabled={pending} onClick={() => start(async () => { const s = await startSetUp(); setSetUp(s); setFailed(!s); })}>
          {pending ? "Preparing…" : "Show my code"}
        </button>
        {failed && <p role="alert" className="answer no">That did not work. Reload the page and try again.</p>}
      </>
    );
  }
  return (
    <>
      <p>Scan this with the authenticator app, then type the 6 digits it shows.</p>
      {/* eslint-disable-next-line @next/next/no-img-element -- a data: image made for this page */}
      <img className="qr" src={setUp.qr} alt="Code to scan with your authenticator app" />
      <details className="more"><summary>I can&apos;t scan it</summary><p>Type this key into the app instead:</p><code>{setUp.secret}</code></details>
      <ActionForm action={checkCode} button="Finish" busy="Checking">
        <input type="hidden" name="factor" value={setUp.factorId} />
        <label>Code<input name="code" inputMode="numeric" autoComplete="one-time-code" maxLength={7} required /></label>
      </ActionForm>
    </>
  );
}
