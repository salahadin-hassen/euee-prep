import { purchaseDeps } from "@/lib/api-deps";
import { failed, respond } from "@/lib/api-response";
import { handleProduct } from "@/lib/purchases";

export const dynamic = "force-dynamic";

/** GET: the lifetime unlock's price (null until decided) and whether it can be bought now. */
export async function GET() {
  try {
    return respond(await handleProduct(purchaseDeps()));
  } catch {
    return failed();
  }
}
