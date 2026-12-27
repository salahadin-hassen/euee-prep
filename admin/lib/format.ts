/** How amounts, times and sizes are written everywhere on the site. Times are Ethiopian. */

const ZONE = "Africa/Addis_Ababa";

/** 1234550 → "12,345.50 birr"; whole amounts drop the cents. */
export function money(minor: number | null | undefined): string {
  if (minor === null || minor === undefined) return "–";
  const whole = Math.floor(Math.abs(minor) / 100).toLocaleString("en-US");
  const cents = Math.abs(minor) % 100;
  return `${minor < 0 ? "−" : ""}${whole}${cents ? `.${String(cents).padStart(2, "0")}` : ""} birr`;
}

/** "350", "1,250.50" → minor units; null when it is not a positive amount. */
export function parseMoney(raw: string): number | null {
  const m = /^(\d{1,9})(?:\.(\d{1,2}))?$/.exec(raw.replace(/[\s,]/g, ""));
  if (!m) return null;
  const minor = Number(m[1]) * 100 + Number((m[2] ?? "").padEnd(2, "0"));
  return minor > 0 ? minor : null;
}

const dateTime = new Intl.DateTimeFormat("en-GB", { timeZone: ZONE, day: "numeric", month: "short", year: "numeric", hour: "2-digit", minute: "2-digit" });
const dateOnly = new Intl.DateTimeFormat("en-GB", { timeZone: ZONE, day: "numeric", month: "short", year: "numeric" });

export const when = (iso: string | null | undefined): string => (iso ? dateTime.format(new Date(iso)) : "–");
export const day = (iso: string | null | undefined): string => (iso ? dateOnly.format(new Date(iso)) : "–");
/** Today in Ethiopia, "2026-12-26". */
export const today = (now = new Date()): string => new Intl.DateTimeFormat("en-CA", { timeZone: ZONE }).format(now);

export function ago(iso: string | null | undefined, now = Date.now()): string {
  if (!iso) return "never";
  const minutes = Math.max(0, Math.floor((now - Date.parse(iso)) / 60_000));
  if (minutes < 1) return "just now";
  const [n, unit] = minutes < 60 ? [minutes, "minute"] : minutes < 48 * 60 ? [Math.floor(minutes / 60), "hour"] : [Math.floor(minutes / 1440), "day"];
  return `${n} ${unit}${n === 1 ? "" : "s"} ago`;
}

export const size = (bytes: number): string =>
  bytes >= 1024 * 1024 ? `${(bytes / 1024 / 1024).toFixed(1)} MB` : `${Math.max(1, Math.round(bytes / 1024))} KB`;

export const count = (n: number, one: string, many = `${one}s`): string => `${n.toLocaleString("en-US")} ${n === 1 ? one : many}`;

/** An Ethiopian mobile number as +2519XXXXXXXX or +2517XXXXXXXX; null for anything else. */
export function parsePhone(raw: string): string | null {
  const m = /^(?:\+?251|0)?([79]\d{8})$/.exec(raw.replace(/[\s-]/g, ""));
  return m ? `+251${m[1]}` : null;
}
