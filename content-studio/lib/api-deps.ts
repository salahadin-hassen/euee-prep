import { supabaseAccessDeps } from "./access-control.ts";
import { supabasePurchaseDeps, type PurchaseDeps } from "./purchases.ts";
import { supabaseAccountDeps, type AccountDeps } from "./student-account.ts";
import { createServiceClient } from "./supabase/service.ts";
import { createPublicClient } from "./supabase/public.ts";

/** Purchase handlers' dependencies, on the service role. */
export function purchaseDeps(): PurchaseDeps {
  const admin = createServiceClient();
  return supabasePurchaseDeps(admin, supabaseAccessDeps(admin).resolveUser);
}

/** Student account handlers' dependencies. */
export function accountDeps(): AccountDeps {
  return supabaseAccountDeps(createServiceClient(), createPublicClient);
}
