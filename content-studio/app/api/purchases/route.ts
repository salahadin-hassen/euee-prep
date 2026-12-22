import { purchaseDeps } from "@/lib/api-deps";
import { failed, jsonBody, refused, respond } from "@/lib/api-response";
import { writeBlockedMessage } from "@/lib/deployment-mode";
import { handleCreatePurchase } from "@/lib/purchases";

export const dynamic = "force-dynamic";

/** POST {idempotency_key} with a student bearer token: create or return the order. */
export async function POST(request: Request) {
  const blocked = writeBlockedMessage();
  if (blocked) return refused(blocked);
  try {
    return respond(await handleCreatePurchase(request.headers, await jsonBody(request), purchaseDeps()));
  } catch {
    return failed();
  }
}
