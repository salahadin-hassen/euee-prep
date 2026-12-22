import { purchaseDeps } from "@/lib/api-deps";
import { failed, refused, respond } from "@/lib/api-response";
import { writeBlockedMessage } from "@/lib/deployment-mode";
import { handleWebhook } from "@/lib/purchases";

export const dynamic = "force-dynamic";

/** POST from the payment provider. Verified by the adapter before anything is written. */
export async function POST(request: Request, { params }: { params: Promise<{ provider: string }> }) {
  const blocked = writeBlockedMessage();
  if (blocked) return refused(blocked);
  try {
    const { provider } = await params;
    const raw = await request.text();
    if (raw.length > 65536) return respond({ status: 413, body: { error: "Too large." } });
    return respond(await handleWebhook(provider, raw, request.headers, purchaseDeps()));
  } catch {
    return failed();
  }
}
