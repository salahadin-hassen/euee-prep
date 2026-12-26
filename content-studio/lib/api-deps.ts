import { supabaseAccessDeps } from "./access-control.ts";
import { supabaseCheckerDeps, type CheckerDeps } from "./payment-checker/server.ts";
import { supabasePurchaseDeps, type PurchaseDeps } from "./purchases.ts";
import { supabaseAccountDeps, type AccountDeps } from "./student-account.ts";
import { createServiceClient } from "./supabase/service.ts";
import { createPublicClient } from "./supabase/public.ts";

/** Purchase handlers' dependencies, on the service role. */
export function purchaseDeps(): PurchaseDeps {
  const admin = createServiceClient();
  return supabasePurchaseDeps(admin, supabaseAccessDeps(admin).resolveUser);
}

/** The payment checker's dependencies, on the service role. */
export function checkerDeps(): CheckerDeps {
  return supabaseCheckerDeps(createServiceClient());
}

/** Student account handlers' dependencies. */
export function accountDeps(): AccountDeps {
  return supabaseAccountDeps(createServiceClient(), createPublicClient);
}
