/**
 * The studio's side of the payment checker (docs/payment-checker.md): hands
 * out one check, takes back what the bank answered, and lets the database
 * decide. Pure handlers; the routes under app/api/payment-checker adapt them.
 */
import { createHash, timingSafeEqual } from "node:crypto";
import { writeBlockedMessage } from "../deployment-mode.ts";
import { MAX_RECEIPT_BYTES } from "./fetch.ts";
import { readReceipt, type PaymentMethod, type Receipt } from "./receipts.ts";

type Env = Record<string, string | undefined>;
export interface CheckerResponse {
  status: number;
  body: Record<string, unknown> | null;
}

export interface Claim {
  order_id: string;
  lease_token: string;
  method: string;
  lookup: string;
}

export interface CheckerDeps {
  claim(): Promise<Claim | null | { error: true }>;
  defer(orderId: string, lease: string, reason: string): Promise<string | { error: true }>;
  settle(orderId: string, lease: string, receipt: Receipt): Promise<string | { error: true }>;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const sha256 = (s: string) => createHash("sha256").update(s).digest();

/**
 * PAYMENT_CHECKER_SECRET can lead to an unlock, so it is its own secret, never
 * the extraction worker's, and a short one is treated as none.
 */
export function checkerRefusal(headers: Headers, env: Env = process.env): CheckerResponse | null {
  const blocked = writeBlockedMessage(env);
  if (blocked) return { status: 403, body: { error: blocked } };
  const secret = env.PAYMENT_CHECKER_SECRET ?? "";
  const given = /^Bearer (.+)$/.exec(headers.get("authorization") ?? "")?.[1] ?? "";
  const ok = secret.length >= 32 && secret !== env.WORKER_SHARED_SECRET && timingSafeEqual(sha256(secret), sha256(given));
  return ok ? null : { status: 401, body: { error: "Unauthorized" } };
}

/** The next transfer to look up: a receipt number and nothing about the student. */
export async function handleClaim(headers: Headers, deps: CheckerDeps, env: Env = process.env): Promise<CheckerResponse> {
  const refusal = checkerRefusal(headers, env);
  if (refusal) return refusal;
  const claim = await deps.claim();
  if (claim && "error" in claim) return { status: 502, body: { error: "Could not read the queue." } };
  if (!claim) return { status: 204, body: null };
  return { status: 200, body: { check_id: claim.order_id, lease_token: claim.lease_token, method: claim.method, lookup: claim.lookup } };
}

/** What the bank answered: its page as it came, or that it did not answer. */
export async function handleResult(headers: Headers, body: unknown, deps: CheckerDeps, env: Env = process.env): Promise<CheckerResponse> {
  const refusal = checkerRefusal(headers, env);
  if (refusal) return refusal;
  const b = (body ?? {}) as Record<string, unknown>;
  const { check_id: id, lease_token: lease, method, receipt } = b;
  if (typeof id !== "string" || !UUID.test(id) || typeof lease !== "string" || !UUID.test(lease)
      || (method !== "telebirr" && method !== "cbe")
      || (receipt !== null && (typeof receipt !== "string" || Buffer.byteLength(receipt) > MAX_RECEIPT_BYTES))) {
    return { status: 400, body: { error: "Invalid result." } };
  }
  const read = receipt === null ? null : readReceipt(method as PaymentMethod, receipt as string);
  const outcome = read?.kind === "receipt"
    ? await deps.settle(id, lease, read.receipt)
    : await deps.defer(id, lease, !read ? "bank_unreachable" : read.kind === "not_found" ? "receipt_not_found" : "receipt_unreadable");
  if (typeof outcome !== "string") return { status: 502, body: { error: "Could not record the result." } };
  // `why` names the missing field, never its value: enough to see a changed page.
  return { status: 200, body: { outcome, ...(read?.kind === "unreadable" ? { why: read.why } : {}) } };
}

/** Real dependencies over a service-role Supabase client. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function supabaseCheckerDeps(supabase: any): CheckerDeps {
  const word = ({ data, error }: { data: unknown; error: unknown }) =>
    error || typeof data !== "string" ? { error: true as const } : data;
  return {
    async claim() {
      const { data, error } = await supabase.rpc("claim_payment_check", { p_lease_seconds: 180 });
      return error ? { error: true } : (data?.[0] ?? null);
    },
    async defer(orderId, lease, reason) {
      return word(await supabase.rpc("defer_payment_check", { p_order_id: orderId, p_lease_token: lease, p_reason: reason }));
    },
    async settle(orderId, lease, r) {
      return word(await supabase.rpc("settle_payment_check", {
        p_order_id: orderId,
        p_lease_token: lease,
        p_provider_reference: r.reference,
        p_provider_status: r.status,
        p_amount_minor: r.amountMinor,
        p_currency: r.currency,
        p_paid_at: r.paidAt,
        p_payer_name: r.payerName,
        p_receiver_name: r.receiverName,
        p_receiver_account: r.receiverAccount,
        p_note: r.note,
      }));
    },
  };
}
