/**
 * Helpers for the studio's payment review screen (docs/payments.md). The
 * decisions themselves are made by database functions that check the
 * administrator role; nothing here grants access.
 */

/** "350" or "350.50" → 35000 / 35050 minor units; null when not a positive amount. */
export function parseMajorAmount(raw: string): number | null {
  const m = /^(\d{1,9})(?:\.(\d{1,2}))?$/.exec(raw.replace(/[\s,]/g, ""));
  if (!m) return null;
  const minor = Number(m[1]) * 100 + Number((m[2] ?? "").padEnd(2, "0"));
  return minor > 0 ? minor : null;
}

/** 35050 → "350.50". */
export function formatMinor(minor: number | null | undefined): string {
  if (minor === null || minor === undefined) return "—";
  return `${Math.floor(minor / 100)}.${String(minor % 100).padStart(2, "0")}`;
}

const MESSAGES: Record<string, string> = {
  under_review: "Marked as under review.",
  already_under_review: "Someone is already reviewing this payment.",
  approved: "Approved. The student now has every paper.",
  already_approved: "This payment was already approved. Nothing changed.",
  rejected: "Rejected. The student will see your reason.",
  already_rejected: "This payment was already rejected.",
  revoked: "Access revoked.",
  already_revoked: "Access was already revoked.",
  amount_mismatch: "The amount you entered is not the order's price. Approve only when the full amount arrived.",
  own_order: "You cannot approve your own purchase. Ask another administrator.",
  invalid_state: "This order is not waiting for a decision.",
  not_found: "No such order.",
};

export function reviewMessage(result: string): string {
  return MESSAGES[result] ?? (result.startsWith("already_") ? "Nothing changed." : `Unexpected result: ${result}`);
}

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

export interface PaymentCheck {
  state: string;
  outcome: string | null;
  reason: string | null;
}

/** One line for the administrator about what the checker found. */
export function checkSummary(check: PaymentCheck | undefined): string {
  if (!check) return "Not checked automatically.";
  const why = check.reason ? (CHECK_REASONS[check.reason] ?? check.reason) : "";
  if (check.state !== "done") return `Waiting for the bank's receipt.${why ? ` Last try: ${why}` : ""}`;
  if (check.outcome === "approved") return "Approved automatically from the bank's receipt.";
  if (check.outcome === "would_approve") return "The receipt passes every rule. Trial mode: approve it yourself after checking the statement.";
  return `Needs you. ${why}`;
}

/** Flags that help the administrator spot a problem before approving. */
export function reviewFlags(order: {
  amount_minor: number;
  declared_amount_minor: number | null;
  paid_at: string | null;
  created_at: string;
  student_has_entitlement: boolean;
}): string[] {
  const flags: string[] = [];
  if (order.declared_amount_minor !== null && order.declared_amount_minor !== order.amount_minor) {
    flags.push("Declared amount differs from the price");
  }
  if (order.paid_at && Date.parse(order.paid_at) < Date.parse(order.created_at)) {
    flags.push("Transfer date is before the order was made");
  }
  if (order.student_has_entitlement) flags.push("Student already has access");
  return flags;
}
