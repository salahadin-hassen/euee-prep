import { purchaseDeps } from "@/lib/api-deps";
import { failed, refused, respond } from "@/lib/api-response";
import { writeBlockedMessage } from "@/lib/deployment-mode";
import { handleCancelOrder } from "@/lib/purchases";

export const dynamic = "force-dynamic";

/** POST: withdraw an order before a transfer is reported. */
export async function POST(request: Request, { params }: { params: Promise<{ orderId: string }> }) {
  const blocked = writeBlockedMessage();
  if (blocked) return refused(blocked);
  try {
    const { orderId } = await params;
    return respond(await handleCancelOrder(request.headers, orderId, purchaseDeps()));
  } catch {
    return failed();
  }
}
