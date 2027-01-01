"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { parseMoney, parsePhone } from "@/lib/format";
import { MAX_NOTES_ZIP_BYTES, publishNotes } from "@/lib/notes-upload";
import { DatabaseError, call, createClient } from "@/lib/supabase";
import { writesAllowed } from "@/lib/writes";

/*
 * Every button on the site. Each one calls a database function as the
 * signed-in person, and that function checks who they are and what it may do.
 */

export interface Result {
  ok: boolean;
  text: string;
}
type Action = (previous: Result | null, form: FormData) => Promise<Result>;

const text = (form: FormData, name: string): string => {
  const v = form.get(name);
  return typeof v === "string" ? v.trim() : "";
};
const no = (message: string): Result => ({ ok: false, text: message });

/** Calls [name] and says what its one-word answer means. */
async function run(name: string, args: Record<string, unknown>, answers: Record<string, [boolean, string]>): Promise<Result> {
  if (!writesAllowed()) return no("This copy of the site is read-only.");
  let answer: string;
  try {
    answer = await call<string>(name, args);
  } catch (e) {
    if (e instanceof DatabaseError) return no(e.message);
    throw e;
  }
  revalidatePath("/", "layout");
  const [ok, message] = answers[answer] ?? [false, "Nothing changed."];
  return { ok, text: message };
}

const DECIDED = "This payment was already decided. Reload the page to see it.";

export const approve: Action = async (_, form) => {
  const seen = parseMoney(text(form, "amount"));
  if (seen === null) return no("Enter the amount you saw arrive.");
  if (text(form, "confirm") !== "yes") return no("Tick the box once you have found the transfer in your account.");
  return run("approve_payment", { p_order_id: text(form, "id"), p_verified_amount_minor: seen, p_note: text(form, "note") || null, ...(text(form, "bank") && { p_bank_reference: text(form, "bank") }) }, {
    approved: [true, "Approved. The student has every paper and note now."],
    already_approved: [true, "This was already approved."],
    amount_mismatch: [false, "That is not the price of this order. Approve only when the full amount arrived."],
    bank_number_needed: [false, "Enter the bank's number for this transfer, FT and 10 letters or digits. It is in your CBE statement."],
    own_order: [false, "You cannot approve your own order."],
    invalid_state: [false, DECIDED],
  });
};

export const reject: Action = async (_, form) => {
  const reason = text(form, "reason");
  if (reason.length < 3) return no("Write a reason. The student will read it.");
  return run("reject_payment", { p_order_id: text(form, "id"), p_reason: reason }, {
    rejected: [true, "Rejected. The student sees your reason and can try again."],
    already_rejected: [true, "This was already rejected."],
    invalid_state: [false, DECIDED],
  });
};

export const refund: Action = async (_, form) => {
  const reason = text(form, "reason");
  if (reason.length < 3) return no("Write why the money went back.");
  if (text(form, "confirm") !== "yes") return no("Tick the box to confirm.");
  return run("revoke_payment", { p_order_id: text(form, "id"), p_reason: reason }, {
    revoked: [true, "Recorded as refunded. The student no longer has access."],
    already_revoked: [true, "This was already refunded."],
    invalid_state: [false, "Only an approved payment can be refunded."],
  });
};

export const setAccess: Action = async (_, form) =>
  run("admin_set_access", { p_user_id: text(form, "id"), p_give: text(form, "give") === "yes", p_reason: text(form, "reason") }, {
    given: [true, "Access given."],
    removed: [true, "Access removed."],
    reason_required: [false, "Write a reason."],
    already_has_access: [true, "This student already has access."],
    no_access: [true, "This student has no access to remove."],
    paid_order: [false, "This student paid. Refund the payment instead."],
    own_account: [false, "You cannot give yourself access."],
  });

const NO_REASON: [boolean, string] = [false, "Write a reason."];

export const releasePhone: Action = async (_, form) =>
  run("admin_release_phone", { p_user_id: text(form, "id"), p_reason: text(form, "reason") }, {
    released: [true, "Released. The next phone the student signs in on becomes the account's phone."],
    no_phone: [true, "No phone holds this account. The student can sign in on the new one."],
    reason_required: NO_REASON,
  });

export const changeNumber: Action = async (_, form) => {
  const free = text(form, "free") === "yes";
  const phone = parsePhone(text(form, "phone"));
  if (!free && !phone) return no("Enter an Ethiopian mobile number, for example 0911 223344.");
  return run("admin_change_number", { p_user_id: text(form, "id"), p_phone: free ? null : phone, p_reason: text(form, "reason") }, {
    changed: [true, "Changed. The student signs in with the new number and the same password."],
    freed: [true, "The number is free. Its owner can sign up with it now."],
    unchanged: [true, "That is the number already."],
    taken: [false, "Another account has that number. Free it there first."],
    has_access: [false, "This account has access or a payment waiting, so it must keep a number. Give it the buyer's right number instead."],
    no_number: [false, "This account does not hold a number."],
    reason_required: NO_REASON,
  });
};

export const resetPassword: Action = async (_, form) => {
  if (!writesAllowed()) return no("This copy of the site is read-only.");
  let answer: { result: string; password?: string };
  try {
    answer = await call("admin_reset_password", { p_user_id: text(form, "id"), p_reason: text(form, "reason") });
  } catch (e) {
    if (e instanceof DatabaseError) return no(e.message);
    throw e;
  }
  if (answer.result === "reason_required") return no("Write a reason.");
  if (answer.result !== "reset" || !answer.password) return no("Nothing changed.");
  // The page is not reloaded: this is the only time the password is shown.
  return { ok: true, text: `New password: ${answer.password}  Send it to the student now. It is not shown again.` };
};

export const setHidden: Action = async (_, form) =>
  run("admin_set_hidden", { p_content_id: text(form, "id"), p_hidden: text(form, "hide") === "yes", p_reason: text(form, "reason") || null }, {
    hidden: [true, "Hidden. Phones that already have it keep it."],
    shown: [true, "Students can see it again."],
    reason_required: [false, "Write a reason."],
  });

export const setFree: Action = async (_, form) =>
  run("admin_set_free", { p_pack_id: text(form, "id"), p_free: text(form, "free") === "yes" }, {
    free: [true, "Free for everyone now."],
    paid: [true, "Needs the unlock now. Phones that already have it keep it."],
  });

export const savePrice: Action = async (_, form) => {
  const price = parseMoney(text(form, "price"));
  if (price === null) return no("Enter a price in birr.");
  return run("admin_save_price", { p_price_minor: price }, {
    saved: [true, "Price saved. Orders already made keep their old price."],
    unchanged: [true, "That is the price already."],
    invalid_price: [false, "Enter a price between 1 and 100,000 birr."],
  });
};

export const saveMethod: Action = async (_, form) =>
  run("admin_save_method", {
    p_id: text(form, "id"), p_account_name: text(form, "name"), p_account_number: text(form, "number"),
    p_instructions: text(form, "instructions"), p_enabled: text(form, "enabled") === "yes",
  }, {
    saved: [true, "Account saved. Students see it at once."],
    incomplete: [false, "Fill in the account name and number before switching it on."],
    invalid_number: [false, "That number does not look right. Telebirr is a phone number; CBE has 13 digits."],
  });

export const saveChecker: Action = async (_, form) => {
  const limit = Number(text(form, "limit"));
  return run("admin_save_checker", { p_mode: text(form, "mode"), p_daily_limit: Number.isInteger(limit) ? limit : null, p_require_note: text(form, "note") === "yes" }, {
    saved: [true, "Saved."],
    invalid: [false, "Choose a mode, and a limit from 1 to 1000."],
  });
};

export const markFixed: Action = async (_, form) =>
  run("admin_mark_error_fixed", { p_fingerprint: text(form, "id") }, {
    fixed: [true, "Marked as fixed. It comes back if a newer app reports it."],
    unchanged: [true, "Already marked."],
  });

export const uploadNotes: Action = async (_, form) => {
  if (!writesAllowed()) return no("This copy of the site is read-only.");
  const file = form.get("file");
  if (!(file instanceof File) || file.size === 0) return no("Choose the notes file.");
  if (file.size > MAX_NOTES_ZIP_BYTES) return no("The file is too large for one subject's notes.");
  const result = await publishNotes(await createClient(), new Uint8Array(await file.arrayBuffer()));
  if ("error" in result) return no(result.error);
  revalidatePath("/", "layout");
  return { ok: true, text: `Published ${result.published.subject_slug} ${result.published.version}, ${result.published.unit_count} units.` };
};

// ── Signing in ─────────────────────────────────────────────────────────────

export const signIn: Action = async (_, form) => {
  if (!writesAllowed()) return no("This copy of the site is read-only.");
  const { error } = await (await createClient()).auth.signInWithPassword({ email: text(form, "email"), password: String(form.get("password") ?? "") });
  if (error) return no(error.status === 429 ? "Too many tries. Wait a few minutes." : "Wrong email or password.");
  redirect("/sign-in");
};

export interface SetUp {
  factorId: string;
  qr: string;
  secret: string;
}

/** Starts linking an authenticator app. */
export async function startSetUp(): Promise<SetUp | null> {
  if (!writesAllowed()) return null;
  const { auth } = await createClient();
  const { data: { user } } = await auth.getUser();
  if (!user || user.factors?.some((f) => f.status === "verified")) return null;
  // Left over from a set-up that was not finished.
  for (const f of user.factors ?? []) await auth.mfa.unenroll({ factorId: f.id });
  const { data, error } = await auth.mfa.enroll({ factorType: "totp", friendlyName: "Authenticator", issuer: "EUEE Prep admin" });
  if (error) return null;
  // Supabase sends the picture unescaped, and a "#" in it would cut it short.
  const svg = data.totp.qr_code.slice(data.totp.qr_code.indexOf("<svg"));
  return { factorId: data.id, qr: `data:image/svg+xml,${encodeURIComponent(svg)}`, secret: data.totp.secret };
}

export const checkCode: Action = async (_, form) => {
  const code = text(form, "code").replace(/\s/g, "");
  if (!/^\d{6}$/.test(code)) return no("Enter the 6 digits from your authenticator app.");
  const { auth } = await createClient();
  let factorId = text(form, "factor");
  if (!factorId) {
    const { data: { user } } = await auth.getUser();
    factorId = user?.factors?.find((f) => f.status === "verified")?.id ?? "";
  }
  if (!factorId) return no("Your sign-in ran out. Reload the page.");
  const { error } = await auth.mfa.challengeAndVerify({ factorId, code });
  if (error) return no(error.status === 429 ? "Too many tries. Wait a few minutes." : "That code did not work. Use the newest one.");
  redirect("/");
};

export async function signOut() {
  await (await createClient()).auth.signOut({ scope: "local" });
  redirect("/sign-in");
}
