/**
 * Opens a receipt at the bank. Used by scripts/payment-checker.ts, which runs
 * in Ethiopia because Telebirr does not answer most servers abroad.
 *
 * Two fixed addresses, no redirects, certificates always checked.
 */
import type { PaymentMethod } from "./receipts.ts";

const ADDRESS: Record<PaymentMethod, { url: string; lookup: RegExp; accept: string }> = {
  telebirr: { url: "https://transactioninfo.ethiotelecom.et/receipt/", lookup: /^[A-Z0-9]{8,20}$/, accept: "text/html" },
  cbe: { url: "https://mbreciept.cbe.com.et/api/receipt/", lookup: /^[A-Za-z0-9-]{15,40}$/, accept: "application/json" },
};

export const MAX_RECEIPT_BYTES = 512 * 1024;

export type FetchResult = { kind: "body"; body: string } | { kind: "unreachable"; why: string };

async function limitedText(response: Response): Promise<string | null> {
  const reader = response.body?.getReader();
  if (!reader) return "";
  const parts: Uint8Array[] = [];
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) return Buffer.concat(parts).toString("utf8");
    size += value.byteLength;
    if (size > MAX_RECEIPT_BYTES) {
      await reader.cancel();
      return null;
    }
    parts.push(value);
  }
}

/** The bank's connection drops often, so a few short tries beat one long one. */
export async function fetchReceipt(
  method: PaymentMethod,
  lookup: string,
  { fetch: get = fetch, tries = 4, timeoutMs = 8000, pauseMs = 1000 } = {},
): Promise<FetchResult> {
  const address = ADDRESS[method];
  if (!address || !address.lookup.test(lookup)) return { kind: "unreachable", why: "not a receipt number" };
  let why = "";
  for (let i = 0; i < tries; i++) {
    if (i > 0) await new Promise((r) => setTimeout(r, pauseMs));
    try {
      const response = await get(address.url + lookup, {
        headers: { accept: address.accept },
        redirect: "error",
        signal: AbortSignal.timeout(timeoutMs),
      });
      const body = await limitedText(response);
      if (body === null) return { kind: "unreachable", why: "answer too large" };
      // CBE sends "no such receipt" with a 502, so its JSON counts whatever the code.
      if (response.ok || (method === "cbe" && /could not retrieve the transaction/i.test(body))) return { kind: "body", body };
      why = `HTTP ${response.status}`;
    } catch (e) {
      const cause = (e as { cause?: { code?: string } }).cause?.code;
      why = cause ?? (e as Error).name;
    }
  }
  return { kind: "unreachable", why };
}
