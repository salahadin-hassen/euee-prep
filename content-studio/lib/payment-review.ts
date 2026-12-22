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
