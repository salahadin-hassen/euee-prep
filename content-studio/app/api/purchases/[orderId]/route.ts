import { purchaseDeps } from "@/lib/api-deps";
import { failed, respond } from "@/lib/api-response";
import { handleOrderStatus } from "@/lib/purchases";

export const dynamic = "force-dynamic";

/** GET: status of the caller's own order (pending, completed, failed, refunded, revoked). */
export async function GET(request: Request, { params }: { params: Promise<{ orderId: string }> }) {
  try {
    const { orderId } = await params;
    return respond(await handleOrderStatus(request.headers, orderId, purchaseDeps()));
  } catch {
    return failed();
  }
}
