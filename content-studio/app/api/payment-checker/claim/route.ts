import { checkerDeps } from "@/lib/api-deps";
import { failed, refused, respond } from "@/lib/api-response";
import { writeBlockedMessage } from "@/lib/deployment-mode";
import { handleClaim } from "@/lib/payment-checker/server";

export const dynamic = "force-dynamic";

/** POST from the payment checker: the next receipt to look up, or 204. */
export async function POST(request: Request) {
  const blocked = writeBlockedMessage();
  if (blocked) return refused(blocked);
  try {
    const { status, body } = await handleClaim(request.headers, checkerDeps());
    return body ? respond({ status, body }) : new Response(null, { status, headers: { "Cache-Control": "no-store" } });
  } catch {
    return failed();
  }
}
