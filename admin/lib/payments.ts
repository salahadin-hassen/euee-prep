/**
 * What a payment looks like to the administrator (docs/payments.md). Nothing
 * here approves anything: the database's functions decide.
 */
import { money, when } from "./format.ts";

export interface BankCheck {
  state: "queued" | "checking" | "done";
  outcome: "approved" | "would_approve" | "needs_review" | null;
  reason: string | null;
  attempts: number;
  provider_reference: string | null;
  provider_status: string | null;
  amount_minor: number | null;
  paid_at: string | null;
  payer_name: string | null;
  receiver_name: string | null;
  receiver_account: string | null;
  note_matches: boolean | null;
  checked_at: string | null;
}

export type OrderStatus = "awaiting_payment" | "submitted" | "under_review" | "approved" | "rejected" | "cancelled" | "revoked";

export interface Order {
  id: string;
  reference: string;
  status: OrderStatus;
  user_id: string;
  email: string | null;
  name: string | null;
  phone: string | null;
  amount_minor: number;
  currency: string;
  method: string | null;
  transaction_reference: string | null;
  declared_amount_minor: number | null;
  paid_at: string | null;
  payer_name: string | null;
  submitted_at: string | null;
  created_at: string;
  decided_at: string | null;
  decided_by: string | null;
  rejection_reason: string | null;
  admin_note: string | null;
  revoked_at: string | null;
  revoke_reason: string | null;
  has_access: boolean;
  check: BankCheck | null;
}

export const STATUS: Record<OrderStatus, string> = {
  awaiting_payment: "Not paid yet",
  submitted: "Waiting for you",
  under_review: "Being checked by an admin",
  approved: "Approved",
  rejected: "Rejected",
  cancelled: "Cancelled",
  revoked: "Refunded",
};
export const isWaiting = (o: { status: OrderStatus }) => o.status === "submitted" || o.status === "under_review";
export const METHOD: Record<string, string> = { telebirr: "Telebirr", cbe: "CBE" };

/** Why the payment checker left a transfer to an administrator. */
export const CHECK_REASONS: Record<string, string> = {
  no_receipt_id: "The student gave a number the bank can't be asked about. Look for it in the statement.",
  bank_unreachable: "The bank's receipt page did not answer.",
  receipt_not_found: "The bank has no receipt with this number. It may be mistyped or made up.",
  receipt_unreadable: "The bank's receipt could not be read. Its page may have changed.",
  wrong_receipt: "The bank returned a receipt with another number.",
  not_completed: "The bank does not mark this transfer as completed.",
  wrong_currency: "The transfer is not in birr.",
  wrong_amount: "The amount on the receipt is not the price.",
  wrong_receiver: "The money went to another account.",
  wrong_receiver_name: "The receiver's name is not the one saved for this account.",
  wrong_time: "The time on the receipt is not possible.",
  paid_before_order: "The money was sent before this order was made.",
  transfer_already_used: "This transfer already paid for another order.",
  transfer_claimed_twice: "Another order names the same transfer.",
  note_names_another_order: "The transfer's note names another order.",
  note_missing: "The transfer's note does not have the order reference.",
  daily_limit: "Today's limit of automatic approvals is reached.",
  taken_by_admin: "An administrator took this order before the checker finished.",
  checker_failed: "The checker stopped several times on this transfer.",
};

/**
 * A CBE receipt link does not say which transfer it is. Unless the checker read
 * the number, the administrator copies it from the statement (approve_payment).
 */
export const needsBankNumber = (o: Order): boolean =>
  o.method === "cbe" && !o.check?.provider_reference && !/^FT[A-Z0-9]{10}$/.test((o.transaction_reference ?? "").replaceAll("-", ""));

/** One line about what the automatic check found. */
export function checkSummary(check: BankCheck | null): string {
  if (!check) return "Not checked automatically.";
  const why = check.reason ? (CHECK_REASONS[check.reason] ?? check.reason) : "";
  if (check.state !== "done") return `Waiting for the bank's receipt.${why ? ` Last try: ${why}` : ""}`;
  if (check.outcome === "approved") return "The bank's receipt passed every rule.";
  if (check.outcome === "would_approve") return "The bank's receipt passed every rule. Trial mode leaves the decision to you.";
  return why;
}

export interface CompareRow {
  label: string;
  expected: string;
  student: string;
  bank: string;
  /** False when what the student or the bank says is not what we expect. */
  ok: boolean | null;
}

/** What should have happened, what the student says, and what the bank says. */
export function compare(o: Order, account: { account_name: string | null; account_number: string | null } | null): CompareRow[] {
  const c = o.check?.checked_at && o.check.provider_reference ? o.check : null;
  const receiverWrong = o.check?.reason === "wrong_receiver" || o.check?.reason === "wrong_receiver_name";
  const early = (iso: string | null | undefined) => Boolean(iso && Date.parse(iso) < Date.parse(o.created_at) - 10 * 60_000);
  return [
    {
      label: "Amount", expected: money(o.amount_minor), student: money(o.declared_amount_minor), bank: c ? money(c.amount_minor) : "–",
      ok: c ? c.amount_minor === o.amount_minor : o.declared_amount_minor === o.amount_minor,
    },
    {
      label: "Paid to", expected: [account?.account_name, account?.account_number].filter(Boolean).join(", ") || "–",
      student: o.method ? (METHOD[o.method] ?? o.method) : "–", bank: c ? [c.receiver_name, c.receiver_account].filter(Boolean).join(", ") : "–",
      ok: c ? !receiverWrong : null,
    },
    {
      label: "Sent at", expected: `After ${when(o.created_at)}`, student: when(o.paid_at), bank: c ? when(c.paid_at) : "–",
      ok: !early(c ? c.paid_at : o.paid_at),
    },
    { label: "Transfer number", expected: "Used once", student: o.transaction_reference ?? "–", bank: c?.provider_reference ?? "–", ok: o.check?.reason === "transfer_already_used" || o.check?.reason === "wrong_receipt" ? false : c ? true : null },
    { label: "Note on the transfer", expected: o.reference, student: "–", bank: c ? (c.note_matches ? "Has the order number" : "Does not have it") : "–", ok: c ? c.note_matches : null },
    { label: "Sender", expected: "–", student: o.payer_name ?? "–", bank: c?.payer_name ?? "–", ok: null },
    { label: "Status at the bank", expected: "Completed", student: "–", bank: c ? (c.provider_status === "COMPLETED" ? "Completed" : (c.provider_status ?? "–")) : "–", ok: c ? c.provider_status === "COMPLETED" : null },
  ];
}

/** A spreadsheet of sales and refunds. */
export function paymentsCsv(rows: Order[]): string {
  // A cell starting with = + - @ would run as a formula in a spreadsheet.
  const cell = (v: string | number | null) => {
    const text = String(v ?? "");
    const safe = typeof v === "string" && /^[=+\-@\t\r]/.test(text) ? `'${text}` : text;
    return `"${safe.replaceAll('"', '""')}"`;
  };
  const lines = rows.map((o) => [
    o.reference, STATUS[o.status], when(o.decided_at), (o.amount_minor / 100).toFixed(2), o.status === "revoked" ? when(o.revoked_at) : "",
    o.method, o.check?.provider_reference ?? o.transaction_reference, o.check?.payer_name ?? o.payer_name, o.name ?? o.email, o.phone, o.decided_by,
  ].map(cell).join(","));
  return `\ufeff${["Order,Status,Approved at,Amount (birr),Refunded at,Method,Transfer number,Sender,Student,Student phone,Approved by", ...lines].join("\r\n")}\r\n`;
}
