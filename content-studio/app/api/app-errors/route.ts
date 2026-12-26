import { appErrorDeps } from "@/lib/api-deps";
import { failed, jsonBody, refused, respond } from "@/lib/api-response";
import { handleAppError } from "@/lib/app-errors";
import { writeBlockedMessage } from "@/lib/deployment-mode";

export const dynamic = "force-dynamic";

/** POST from the app when something broke in it. See lib/app-errors.ts. */
export async function POST(request: Request) {
  const blocked = writeBlockedMessage();
  if (blocked) return refused(blocked);
  try {
    return respond(await handleAppError(request.headers, await jsonBody(request), appErrorDeps()));
  } catch {
    return failed();
  }
}
