/**
 * POST /api/app-errors: the app says where it broke (docs/admin-site.md).
 *
 * A report holds the error's type, up to six places in our own code, the app
 * version and "android". Anything else is refused rather than stored, so text
 * from the app or about the student cannot end up in the database.
 */
import { writeBlockedMessage } from "./deployment-mode.ts";
import { clientIp, pseudonym } from "./paper-download.ts";

type Env = Record<string, string | undefined>;

export interface AppErrorReport {
  kind: string;
  place: string;
  fatal: boolean;
  appVersion: string;
  os: string;
  clientHash: string;
}
export interface AppErrorDeps {
  record(report: AppErrorReport): Promise<string | { error: true }>;
}

const KIND = /^[A-Za-z_][A-Za-z0-9_<>]{0,79}$/;
const FRAME = /^[A-Za-z0-9_/-]{1,80}\.dart:[0-9]{1,6}$/;
const VERSION = /^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}$/;

export async function handleAppError(
  headers: Headers,
  body: unknown,
  deps: AppErrorDeps,
  env: Env = process.env,
): Promise<{ status: number; body: Record<string, unknown> }> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return { status: 403, body: { error: blocked } };
  const b = (body ?? {}) as Record<string, unknown>;
  const frames = b.frames;
  if (typeof b.kind !== "string" || !KIND.test(b.kind)
      || !Array.isArray(frames) || frames.length > 6 || !frames.every((f) => typeof f === "string" && FRAME.test(f))
      || typeof b.app_version !== "string" || !VERSION.test(b.app_version)
      || (b.os !== "android" && b.os !== "ios") || typeof b.fatal !== "boolean") {
    return { status: 400, body: { error: "Invalid report." } };
  }
  const outcome = await deps.record({
    kind: b.kind, place: frames.join("\n"), fatal: b.fatal, appVersion: b.app_version, os: b.os,
    clientHash: pseudonym("ip", clientIp(headers), env),
  });
  if (typeof outcome !== "string") return { status: 502, body: { error: "Could not record the report." } };
  return { status: outcome === "limited" ? 429 : 200, body: { outcome } };
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function supabaseAppErrorDeps(supabase: any): AppErrorDeps {
  return {
    async record(r) {
      const { data, error } = await supabase.rpc("report_app_error", {
        p_kind: r.kind, p_place: r.place, p_fatal: r.fatal, p_app_version: r.appVersion, p_os: r.os, p_client_hash: r.clientHash,
      });
      return error || typeof data !== "string" ? { error: true } : data;
    },
  };
}
