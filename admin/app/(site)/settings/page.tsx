import { saveChecker, saveMethod, savePrice } from "@/app/actions";
import { ActionForm } from "@/components/forms";
import { ago, money } from "@/lib/format";
import type { Settings } from "@/lib/settings";
import { call } from "@/lib/supabase";

export const metadata = { title: "Settings" };

const MODES = [
  ["off", "Off", "You check every payment yourself."],
  ["shadow", "Trial", "It reads each receipt and shows you what it would do. You still decide."],
  ["on", "On", "It approves a payment when the bank's receipt passes every rule. Everything else waits for you."],
] as const;

export default async function SettingsPage() {
  const { product, methods, checker, admins } = await call<Settings>("admin_settings");
  return (
    <>
      <h1>Settings</h1>
      <section>
        <h2>Price</h2>
        <p>{product.price_minor === null ? "There is no price yet, so nobody can buy." : `Students pay ${money(product.price_minor)} once for everything.`}</p>
        <ActionForm action={savePrice} button="Save price">
          <label>Price in birr<input name="price" inputMode="decimal" defaultValue={product.price_minor === null ? "" : product.price_minor / 100} required autoComplete="off" /></label>
        </ActionForm>
      </section>
      <section>
        <h2>Where students send money</h2>
        <p>Write the name exactly as the bank&apos;s receipt shows it. The automatic check compares it.</p>
        <div className="choices">
          {methods.map((m) => (
            <div key={m.id}>
              <h3>{m.display_name} <span className={`tag ${m.enabled ? "good" : ""}`}>{m.enabled ? "On" : "Off"}</span></h3>
              <ActionForm action={saveMethod} button={`Save ${m.id === "cbe" ? "CBE" : "Telebirr"} account`}>
                <input type="hidden" name="id" value={m.id} />
                <label>Account name<input name="name" defaultValue={m.account_name ?? ""} maxLength={120} autoComplete="off" /></label>
                <label>{m.id === "cbe" ? "Account number" : "Phone number"}<input name="number" inputMode="numeric" defaultValue={m.account_number ?? ""} maxLength={40} autoComplete="off" /></label>
                <label>Extra instructions <span className="hint">Optional. Shown to students.</span><textarea name="instructions" defaultValue={m.instructions ?? ""} maxLength={600} /></label>
                <label className="tick"><input type="checkbox" name="enabled" value="yes" defaultChecked={m.enabled} />Students can pay here</label>
              </ActionForm>
            </div>
          ))}
        </div>
      </section>
      <section>
        <h2>Automatic payment check</h2>
        <p>The checker program last reported {ago(checker.last_seen_at)}.</p>
        <ActionForm action={saveChecker} button="Save">
          {MODES.map(([id, name, what]) => (
            <label className="tick" key={id}><input type="radio" name="mode" value={id} defaultChecked={checker.mode === id} /><span><strong>{name}</strong><br />{what}</span></label>
          ))}
          <label>Most it may approve in 24 hours<input name="limit" type="number" min={1} max={1000} defaultValue={checker.daily_limit} required /></label>
          <label className="tick"><input type="checkbox" name="note" value="yes" defaultChecked={checker.require_order_note} /><span>The transfer&apos;s note must have the order number<br /><span className="soft small">Keep this on. Without it, someone could use a receipt they were shown by another student.</span></span></label>
        </ActionForm>
      </section>
      <section>
        <h2>Who can open this site</h2>
        <dl className="facts">{admins.map((a) => <Admin key={a.email} {...a} />)}</dl>
        <p className="soft">Adding or removing an administrator is done in Supabase, not here.</p>
      </section>
    </>
  );
}

const Admin = ({ email, role, last_sign_in_at }: Settings["admins"][number]) => <><dt className="clip">{email}</dt><dd>{role === "owner" ? "Owner" : "Administrator"}, last signed in {ago(last_sign_in_at)}</dd></>;
