/**
 * The payment checker (docs/payment-checker.md). Asks the studio for a reported
 * transfer, opens its receipt at the bank, and sends back what the bank said.
 * It holds no database key and decides nothing.
 *
 * Run it on a computer in Ethiopia: Telebirr rarely answers from abroad.
 *
 *   STUDIO_URL=https://... PAYMENT_CHECKER_SECRET=... \
 *     node --experimental-strip-types scripts/payment-checker.ts [--once]
 *
 * Its log holds no receipt, transaction number or name.
 */
import { pathToFileURL } from "node:url";
import { fetchReceipt } from "../lib/payment-checker/fetch.ts";
import type { PaymentMethod } from "../lib/payment-checker/receipts.ts";

export interface CheckerConfig {
  studioUrl: string;
  secret: string;
  fetch?: typeof fetch;
  lookUp?: typeof fetchReceipt;
  log?: (line: string) => void;
}

export function readConfig(env: Record<string, string | undefined>): CheckerConfig {
  const url = new URL(env.STUDIO_URL ?? "");
  const local = url.hostname === "localhost" || url.hostname === "127.0.0.1";
  if (url.protocol !== "https:" && !local) throw new Error("STUDIO_URL must start with https://");
  const secret = env.PAYMENT_CHECKER_SECRET ?? "";
  if (secret.length < 32) throw new Error("PAYMENT_CHECKER_SECRET must have at least 32 characters");
  // Without certificate checks, anyone on the network could answer as the bank.
  if (env.NODE_TLS_REJECT_UNAUTHORIZED === "0") throw new Error("Unset NODE_TLS_REJECT_UNAUTHORIZED: it lets anyone answer as the bank");
  return { studioUrl: url.origin, secret };
}

/** Handles one transfer. False when there was none. */
export async function checkOne({ studioUrl, secret, fetch: call = fetch, lookUp = fetchReceipt, log = console.log }: CheckerConfig): Promise<boolean> {
  const post = (path: string, body: unknown) =>
    call(`${studioUrl}/api/payment-checker/${path}`, {
      method: "POST",
      headers: { authorization: `Bearer ${secret}`, "content-type": "application/json" },
      body: JSON.stringify(body),
      redirect: "error",
      signal: AbortSignal.timeout(20_000),
    });

  const claimed = await post("claim", {});
  if (claimed.status === 204) return false;
  if (!claimed.ok) throw new Error(`the studio answered ${claimed.status} to claim`);
  const claim = (await claimed.json()) as { check_id: string; lease_token: string; method: PaymentMethod; lookup: string };

  const found = await lookUp(claim.method, claim.lookup);
  // If this fails, the studio hands the same transfer out again in 3 minutes.
  const sent = await post("result", {
    check_id: claim.check_id,
    lease_token: claim.lease_token,
    method: claim.method,
    receipt: found.kind === "body" ? found.body : null,
  });
  if (!sent.ok) throw new Error(`the studio answered ${sent.status} to result`);
  const result = (await sent.json()) as { outcome: string; why?: string };
  const why = found.kind === "unreachable" ? found.why : result.why;
  log(`${new Date().toISOString()} ${claim.method} ${result.outcome}${why ? ` (${why})` : ""}`);
  return true;
}

async function main() {
  const config = readConfig(process.env);
  const once = process.argv.includes("--once");
  let stop = false;
  for (const signal of ["SIGINT", "SIGTERM"] as const) process.on(signal, () => { stop = true; });
  console.log(`payment checker for ${config.studioUrl}`);
  let failures = 0;
  while (!stop) {
    let busy = false;
    try {
      busy = await checkOne(config);
      failures = 0;
    } catch (e) {
      failures++;
      console.error(`${new Date().toISOString()} ${(e as Error).message}`);
      if (once) process.exitCode = 1;
    }
    if (once && !busy) break;
    // 20 seconds when idle, up to 5 minutes while the studio is not answering.
    const wait = busy ? 1000 : Math.min(20_000 * 2 ** Math.min(failures, 4), 300_000);
    for (let t = 0; t < wait && !stop; t += 500) await new Promise((r) => setTimeout(r, 500));
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main();
