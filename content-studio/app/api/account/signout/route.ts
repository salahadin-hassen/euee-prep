import { accountDeps } from "@/lib/api-deps";
import { failed, refused, respond } from "@/lib/api-response";
import { writeBlockedMessage } from "@/lib/deployment-mode";
import { handleSignOut } from "@/lib/student-account";

export const dynamic = "force-dynamic";

/** Student sign-in step; see lib/student-account.ts. */
export async function POST(request: Request) {
  const blocked = writeBlockedMessage();
  if (blocked) return refused(blocked);
  try {
    return respond(await handleSignOut(request.headers, accountDeps()));
  } catch {
    return failed();
  }
}
