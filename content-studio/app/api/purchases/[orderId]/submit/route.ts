import { purchaseDeps } from "@/lib/api-deps";
import { failed, jsonBody, refused, respond } from "@/lib/api-response";
import { writeBlockedMessage } from "@/lib/deployment-mode";
import { handleSubmitPayment } from "@/lib/purchases";

export const dynamic = "force-dynamic";

/** POST: the student reports their transfer. Grants nothing; an admin checks it. */
export async function POST(request: Request, { params }: { params: Promise<{ orderId: string }> }) {
  const blocked = writeBlockedMessage();
  if (blocked) return refused(blocked);
  try {
    const { orderId } = await params;
    return respond(await handleSubmitPayment(request.headers, orderId, await jsonBody(request), purchaseDeps()));
  } catch {
    return failed();
  }
}
