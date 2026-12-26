import { checkerDeps } from "@/lib/api-deps";
import { failed, jsonBody, refused, respond } from "@/lib/api-response";
import { writeBlockedMessage } from "@/lib/deployment-mode";
import { MAX_RECEIPT_BYTES } from "@/lib/payment-checker/fetch";
import { checkerRefusal, handleResult } from "@/lib/payment-checker/server";

export const dynamic = "force-dynamic";

/** POST from the payment checker: what the bank answered. The database decides. */
export async function POST(request: Request) {
  const blocked = writeBlockedMessage();
  if (blocked) return refused(blocked);
  try {
    // Before reading a large body from anyone.
    const refusal = checkerRefusal(request.headers);
    if (refusal) return respond({ status: refusal.status, body: refusal.body ?? {} });
    // JSON escaping can double a page's size.
    const { status, body } = await handleResult(request.headers, await jsonBody(request, 2 * MAX_RECEIPT_BYTES + 1024), checkerDeps());
    return respond({ status, body: body ?? {} });
  } catch {
    return failed();
  }
}
