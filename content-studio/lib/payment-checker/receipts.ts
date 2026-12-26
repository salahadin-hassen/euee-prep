/**
 * Reads the receipts Telebirr and CBE publish (docs/payment-checker.md). Pure:
 * text in, facts out. It decides nothing; settle_payment_check in the database
 * does.
 *
 * Strict on purpose. A field that is missing, repeated or in an unexpected
 * form makes the whole receipt unreadable, and an administrator looks at it.
 * Nothing is guessed: a wrong guess here is money.
 *
 * The receipt addresses and CBE's field names were learned from cheki
 * (https://github.com/1RB/cheki, MIT). No code was copied.
 */

export type PaymentMethod = "telebirr" | "cbe";

export interface Receipt {
  /** The bank's own transaction number. */
  reference: string;
  /** "COMPLETED" only when the bank says exactly that; otherwise its own word. */
  status: string;
  amountMinor: number;
  currency: string;
  /** ISO time. The banks print Ethiopian time (UTC+3, no daylight saving). */
  paidAt: string;
  payerName: string | null;
  receiverName: string;
  receiverAccount: string;
  /** What the payer wrote. Untrusted text: only ever searched for an order reference. */
  note: string | null;
}

export type ReceiptResult =
  | { kind: "receipt"; receipt: Receipt }
  /** The bank answered that it has no such receipt (it may appear shortly). */
  | { kind: "not_found" }
  | { kind: "unreadable"; why: string };

const unreadable = (why: string): ReceiptResult => ({ kind: "unreadable", why });

/** "1,234.50" → 123450. Null for anything that is not plainly an amount. */
export function amountToMinor(raw: string): number | null {
  const m = /^(\d{1,3}(?:,\d{3})+|\d{1,9})(?:\.(\d{1,2}))?$/.exec(raw.trim());
  if (!m) return null;
  const minor = Number(m[1].replaceAll(",", "")) * 100 + Number((m[2] ?? "").padEnd(2, "0"));
  return Number.isSafeInteger(minor) && minor > 0 ? minor : null;
}

function ethiopianTime(y: number, mo: number, d: number, h: number, mi: number, s: number): string | null {
  const t = new Date(Date.UTC(y, mo - 1, d, h, mi, s));
  const real = t.getUTCFullYear() === y && t.getUTCMonth() === mo - 1 && t.getUTCDate() === d
    && t.getUTCHours() === h && t.getUTCMinutes() === mi && t.getUTCSeconds() === s;
  return real ? new Date(t.getTime() - 3 * 3600_000).toISOString() : null;
}

/** Telebirr: "26-12-2026 14:30:05", day first. */
export function telebirrTime(raw: string): string | null {
  const m = /^(\d{2})-(\d{2})-(\d{4}) (\d{2}):(\d{2}):(\d{2})$/.exec(raw);
  return m ? ethiopianTime(+m[3], +m[2], +m[1], +m[4], +m[5], +m[6]) : null;
}

const MONTHS = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];

/** CBE: "Oct 3, 2026, 9:05 AM" or "5/20/2026, 7:29:00 PM", month first. */
export function cbeTime(raw: string): string | null {
  const text = raw.replace(/\s+/g, " ").trim();
  const m = /^(?:([A-Za-z]{3}) (\d{1,2}), |(\d{1,2})\/(\d{1,2})\/)(\d{4}), (\d{1,2}):(\d{2})(?::(\d{2}))? (AM|PM)$/i.exec(text);
  if (!m) return null;
  const month = m[1] ? MONTHS.indexOf(m[1].toLowerCase()) + 1 : +m[3];
  const hour = +m[6];
  if (month < 1 || hour < 1 || hour > 12) return null;
  return ethiopianTime(+m[5], month, +(m[2] ?? m[4]), (hour % 12) + (m[9].toUpperCase() === "PM" ? 12 : 0), +m[7], +(m[8] ?? 0));
}

const ENTITIES: Record<string, string> = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " " };
function plainText(html: string): string {
  return html
    .replace(/&(?:#(\d{1,7})|#x([0-9a-f]{1,6})|([a-z]{1,10}));/gi, (all, dec, hex, name) => {
      if (name) return ENTITIES[name.toLowerCase()] ?? all;
      const code = dec ? Number(dec) : parseInt(hex, 16);
      return code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : all;
    })
    .replace(/\s+/g, " ")
    .trim();
}

/**
 * The text of every innermost table cell, in page order. One pass: a page can
 * be half a megabyte, and a backtracking search over a broken one takes
 * minutes. Null when a tag or comment never ends.
 */
function tableCells(html: string): string[] | null {
  const lower = html.toLowerCase();
  const cells: string[] = [];
  let cell: string[] | null = null;
  let i = 0;
  while (i < html.length) {
    const tag = html.indexOf("<", i);
    cell?.push(html.slice(i, tag < 0 ? html.length : tag));
    if (tag < 0) break;
    if (html.startsWith("<!--", tag)) {
      const end = html.indexOf("-->", tag + 4);
      if (end < 0) return null;
      i = end + 3;
      continue;
    }
    const end = html.indexOf(">", tag);
    if (end < 0) return null;
    const name = /^<(\/?[a-z][a-z0-9]*)/.exec(lower.slice(tag, tag + 12))?.[1];
    i = end + 1;
    if (name === "script" || name === "style") {
      const close = lower.indexOf(`</${name}`, i);
      if (close < 0) return null;
      i = close;
    } else if (name === "td") cell = [];
    else if (name === "table") cell = null;
    else if (name === "/td") {
      if (cell) cells.push(plainText(cell.join("")));
      cell = null;
    } else cell?.push(" ");
  }
  return cells;
}

/** The English half of a "አማርኛ/English" label, without a final full stop. */
const labelOf = (cell: string) => cell.slice(cell.lastIndexOf("/") + 1).trim().replace(/\s*[.:]$/, "").toLowerCase();

const TELEBIRR_LABELS = {
  payerName: "payer name",
  receiverName: "credited party name",
  receiverAccount: "credited party account no",
  status: "transaction status",
  reference: "invoice no",
  paidAt: "payment date",
  amount: "settled amount",
} as const;

/**
 * Telebirr's receipt page: a table of label and value cells, then an invoice
 * table with three headings in a row above their three values.
 *
 * The payer's own note is printed on the same page. If Telebirr ever failed to
 * escape it, a payer could write a second "Settled Amount" cell, so every
 * label must appear exactly once.
 */
export function readTelebirrReceipt(html: string): ReceiptResult {
  if (/this request is not correct/i.test(html)) return { kind: "not_found" };
  if (!/telebirr/i.test(html)) return unreadable("not a Telebirr page");
  const cells = tableCells(html);
  if (!cells) return unreadable("a broken page");
  const labels = cells.map(labelOf);

  const at = {} as Record<keyof typeof TELEBIRR_LABELS, number>;
  for (const [field, label] of Object.entries(TELEBIRR_LABELS) as [keyof typeof TELEBIRR_LABELS, string][]) {
    const first = labels.indexOf(label);
    if (first < 0) return unreadable(`no "${label}"`);
    if (labels.indexOf(label, first + 1) >= 0) return unreadable(`"${label}" appears twice`);
    at[field] = first;
  }
  if (at.paidAt !== at.reference + 1 || at.amount !== at.reference + 2) return unreadable("the invoice table changed");

  const reference = cells[at.amount + 1] ?? "";
  const paidAt = telebirrTime(cells[at.amount + 2] ?? "");
  const amount = /^(\S+) Birr$/i.exec(cells[at.amount + 3] ?? "");
  const amountMinor = amount ? amountToMinor(amount[1]) : null;
  if (!/^[A-Z0-9]{8,20}$/.test(reference)) return unreadable("no transaction number");
  if (!paidAt) return unreadable("no payment time");
  if (amountMinor === null) return unreadable("no amount");

  const receiverName = cells[at.receiverName + 1] ?? "";
  const receiverAccount = cells[at.receiverAccount + 1] ?? "";
  const status = cells[at.status + 1] ?? "";
  if (!receiverName || !receiverAccount || !status) return unreadable("no receiver or status");

  const notes = labels.flatMap((l, i) => (l === "customer note" || l === "payment reason" ? [cells[i + 1] ?? ""] : []));
  return {
    kind: "receipt",
    receipt: {
      reference,
      status: /^completed$/i.test(status) ? "COMPLETED" : status.toUpperCase(),
      amountMinor,
      currency: "ETB",
      paidAt,
      payerName: cells[at.payerName + 1] || null,
      receiverName,
      receiverAccount,
      note: notes.join(" ").trim() || null,
    },
  };
}

const text = (v: unknown): string => (typeof v === "string" ? v.replace(/\s+/g, " ").trim() : "");
const object = (v: unknown): Record<string, unknown> | null =>
  v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, unknown>) : null;

/** CBE's receipt as JSON, the answer its own receipt page reads. */
export function readCbeReceipt(body: string): ReceiptResult {
  let doc: Record<string, unknown> | null;
  try {
    doc = object(JSON.parse(body));
  } catch {
    return unreadable("not JSON");
  }
  // CBE says the same for an id it never issued and for one it can't serve now.
  if (doc?.error === true && /could not retrieve the transaction/i.test(`${text(doc.message)} ${text(doc.statusMessage)}`)) {
    return { kind: "not_found" };
  }
  const p = object(doc?.payment);
  if (!p) return unreadable("no payment");

  const reference = text(p.referenceNo).toUpperCase();
  const paidAt = cbeTime(text(p.dateTime));
  // "250.00 ETB", or a bare number with the currency beside it.
  const amount = /^(\S+)(?: ([A-Z]{3}))?$/.exec(typeof p.amount === "number" ? String(p.amount) : text(p.amount));
  const amountMinor = amount ? amountToMinor(amount[1]) : null;
  const currency = (amount?.[2] ?? text(p.currency)).toUpperCase();
  const receiverName = text(p.receiver);
  const receiverAccount = text(p.receiverAccount);
  if (!/^[A-Z0-9]{8,30}$/.test(reference)) return unreadable("no transaction number");
  if (!paidAt) return unreadable("no payment time");
  if (amountMinor === null || !currency) return unreadable("no amount");
  // Money sent to another bank, a shop or a bill has no receiver here.
  if (!receiverName || !receiverAccount) return unreadable("no receiver");

  const status = text(p.status).toUpperCase();
  const other = text(p.thirdPartyStatus).toUpperCase();
  const completed = status === "COMPLETED" && text(p.statusDesc).toUpperCase() !== "FAILURE" && (!other || other === "SUCCESS");
  return {
    kind: "receipt",
    receipt: {
      reference,
      status: completed ? "COMPLETED" : `NOT COMPLETED (${status || "NO STATUS"}${other ? `, ${other}` : ""})`,
      amountMinor,
      currency,
      paidAt,
      payerName: text(p.payer) || null,
      receiverName,
      receiverAccount,
      note: text(p.reason) || null,
    },
  };
}

export const readReceipt = (method: PaymentMethod, body: string): ReceiptResult =>
  method === "telebirr" ? readTelebirrReceipt(body) : readCbeReceipt(body);

/**
 * What the student typed or pasted, as the reference to store. Receipt links
 * become the id in them; everything else is returned as it came, for
 * submit_payment to judge.
 */
export function referenceFromInput(method: string, input: string): string {
  const raw = input.replace(/\s/g, "");
  if (method === "cbe") {
    const link = /^(?:https?:\/\/)?mbreciept\.cbe\.com\.et\/([A-Za-z0-9-]{15,40})\/?$/i.exec(raw);
    if (link) return link[1];
    const old = /^(?:https?:\/\/)?apps\.cbe\.com\.et(?::100)?\/\?id=(FT[A-Z0-9]{10})\d{8}$/i.exec(raw);
    if (old) return old[1];
  }
  if (method === "telebirr") {
    const link = /^(?:https?:\/\/)?transactioninfo\.ethiotelecom\.et\/receipt\/([A-Z0-9]{8,20})\/?$/i.exec(raw);
    if (link) return link[1];
  }
  return raw;
}
