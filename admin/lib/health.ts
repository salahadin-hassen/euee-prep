/**
 * Asks the student server the same questions the app asks, from outside, and
 * turns everything known into what needs doing.
 */
import { ago, count } from "./format.ts";

export interface Probe {
  name: string;
  ok: boolean;
  ms: number;
  detail: string;
}
export interface ServerHealth {
  configured: boolean;
  probes: Probe[];
  papers: number | null;
  /** True once the server sells papers (PAPER_ACCESS_MODE=tiered). */
  selling: boolean | null;
}

type Get = (url: string, init: RequestInit) => Promise<Response>;

export async function serverHealth(base = process.env.APP_SERVER_URL, get: Get = fetch): Promise<ServerHealth> {
  if (!base) return { configured: false, probes: [], papers: null, selling: null };
  const ask = async (name: string, path: string, list?: string) => {
    const started = Date.now();
    try {
      const r = await get(base.replace(/\/$/, "") + path, { signal: AbortSignal.timeout(8000), cache: "no-store", redirect: "error" });
      const body = r.ok ? ((await r.json()) as Record<string, unknown>) : {};
      const rows = list ? body[list] : null;
      const ok = r.ok && (!list || Array.isArray(rows));
      const detail = !r.ok ? `answered with error ${r.status}` : !ok ? "answered something unexpected" : Array.isArray(rows) ? `${rows.length} listed` : "answering";
      return { probe: { name, ok, ms: Date.now() - started, detail }, rows: ok && Array.isArray(rows) ? (rows as Record<string, unknown>[]) : null };
    } catch {
      return { probe: { name, ok: false, ms: Date.now() - started, detail: "did not answer" }, rows: null };
    }
  };
  const [papers, notes, product] = await Promise.all([
    ask("Paper list", "/api/published-papers", "papers"),
    ask("Notes list", "/api/notes", "notes"),
    ask("Buying", "/api/purchases/product"),
  ]);
  return {
    configured: true,
    probes: [papers.probe, notes.probe, product.probe],
    papers: papers.rows?.length ?? null,
    selling: papers.rows?.length ? papers.rows.some((p) => "access" in p) : null,
  };
}

export interface Home {
  generated_at: string;
  payments: { waiting: number; oldest_waiting_at: string | null; checking: number; sold_total: number; earned_total: number; sold_30d: number; earned_30d: number; refunded_30d: number; automatic_30d: number };
  students: { total: number; new_7d: number; with_access: number; free_access: number };
  content: { papers: number; free_papers: number; notes: number; hidden: number };
  downloads: { allowed_24h: number; refused_24h: number };
  errors: { open: number; open_fatal: number; times_today: number };
  checker: { mode: "off" | "shadow" | "on"; last_seen_at: string | null; daily_limit: number; automatic_24h: number };
  selling: { price_minor: number | null; currency: string | null; methods: number };
  security_7d: { price: number; accounts: number; roles: number };
  days: { day: string; earned: number; students: number; downloads: number }[];
}

export interface Task {
  urgent: boolean;
  text: string;
  detail: string;
  href: string;
}

const HOUR = 3600_000;

/** What needs the administrator, most urgent first. */
export function tasks(h: Home, server: ServerHealth, now = Date.now()): Task[] {
  const list: Task[] = [];
  const add = (urgent: boolean, text: string, detail: string, href: string) => list.push({ urgent, text, detail, href });

  for (const p of server.probes.filter((p) => !p.ok)) add(true, `${p.name} is not working for students`, `The app's server ${p.detail}.`, "/health");
  if (server.papers !== null && server.papers < h.content.papers - h.content.hidden) {
    add(true, "Students see fewer papers than you published", `The app lists ${server.papers}, and ${h.content.papers - h.content.hidden} should be there.`, "/content");
  }
  if (server.selling && h.content.free_papers === 0) add(true, "No paper is free", "Every paper is locked, so new students have nothing to try.", "/content");
  if (server.selling && (h.selling.price_minor === null || h.selling.methods === 0)) {
    add(true, "Papers are locked but nobody can buy", h.selling.price_minor === null ? "There is no price yet." : "No payment account is switched on.", "/settings");
  }

  const waited = h.payments.oldest_waiting_at ? now - Date.parse(h.payments.oldest_waiting_at) : 0;
  const checking = h.checker.mode === "on" ? h.payments.checking : 0;
  if (h.payments.waiting > 0) {
    const old = waited > 24 * HOUR;
    const oldest = `The oldest was reported ${ago(h.payments.oldest_waiting_at, now)}.`;
    if (checking === h.payments.waiting && !old) add(false, `${count(checking, "payment")} being checked automatically`, `Nothing to do yet. ${oldest}`, "/payments");
    else add(old, `${count(h.payments.waiting, "payment")} to check`, `${oldest}${checking ? ` The automatic check is still working on ${checking}.` : ""}`, "/payments");
  }

  if (h.checker.mode !== "off" && (!h.checker.last_seen_at || now - Date.parse(h.checker.last_seen_at) > HOUR / 4)) {
    add(true, "The payment checker has stopped", `It last reported ${ago(h.checker.last_seen_at, now)}. Payments wait for you until it runs again.`, "/health");
  }
  if (h.checker.mode === "on" && h.checker.automatic_24h >= h.checker.daily_limit) {
    add(false, "The automatic approval limit is reached", `${h.checker.automatic_24h} in the last 24 hours. The rest wait for you.`, "/settings");
  }
  if (h.errors.open_fatal > 0) add(true, `${count(h.errors.open_fatal, "screen")} in the app ${h.errors.open_fatal === 1 ? "is" : "are"} breaking`, "See where on the Health page.", "/health");
  else if (h.errors.open > 0) add(false, `${count(h.errors.open, "app error")} to look at`, `Seen ${count(h.errors.times_today, "time")} today.`, "/health");
  if (h.downloads.refused_24h >= 200) add(false, `${count(h.downloads.refused_24h, "download")} refused in a day`, "Someone may be copying papers in bulk.", "/health");

  const changes = h.security_7d.price + h.security_7d.accounts + h.security_7d.roles;
  if (changes > 0) add(false, `${count(changes, "sensitive change")} this week`, "To the price, a payment account or who is an admin. Check that each was you.", "/history");
  return list.sort((a, b) => Number(b.urgent) - Number(a.urgent));
}
