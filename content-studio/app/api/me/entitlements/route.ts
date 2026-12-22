import { purchaseDeps } from "@/lib/api-deps";
import { failed, respond } from "@/lib/api-response";
import { handleEntitlements } from "@/lib/purchases";

export const dynamic = "force-dynamic";

/** GET with a student bearer token: the account's entitlements (restore and refresh). */
export async function GET(request: Request) {
  try {
    return respond(await handleEntitlements(request.headers, purchaseDeps()));
  } catch {
    return failed();
  }
}
