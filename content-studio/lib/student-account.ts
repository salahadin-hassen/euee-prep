/**
 * Student accounts for purchases and restore (docs/access-control.md).
 *
 * Students sign in with an emailed one-time code. Accounts exist only to hold
 * the lifetime entitlement; the free trial never needs one.
 *
 *   POST /api/account/code     {email, phone}       → sends a code (creates the student account if new)
 *   POST /api/account/verify   {email, phone, code} → session tokens; saves the phone number
 *
 * The phone number is required but only stored: no SMS is sent, and it is not
 * a way to sign in. It helps match a Telebirr transfer to an account.
 *   POST /api/account/refresh  {refresh_token} → fresh session tokens
 *
 * Why through the studio server instead of straight to Supabase Auth:
 *   - public sign-up stays OFF; the server creates student accounts with the
 *     admin API and app_metadata.account_type = 'student', which the user
 *     cannot set, so students never receive a studio profile;
 *   - a staff account's email is never sent a code here, so a staff session
 *     can't end up inside the student app;
 *   - per-network and per-email rate limits sit in front of Supabase's own.
 */

import { AUTH_UNAVAILABLE, isTemporaryAuthError } from "./access-control.ts";
import { writeBlockedMessage } from "./deployment-mode.ts";
import { clientIp, pseudonym } from "./paper-download.ts";

type Env = Record<string, string | undefined>;

export interface StudentSession {
  access_token: string;
  refresh_token: string;
  expires_in: number;
  user: { id: string; email: string | null; isStudent: boolean };
}

export interface AccountDeps {
  accountKind(email: string): Promise<"none" | "student" | "staff" | { error: true }>;
  createStudent(email: string): Promise<boolean>;
  /** "limited" when the email service refused because too many were sent. */
  sendCode(email: string): Promise<"sent" | "limited" | "failed">;
  verifyCode(email: string, code: string): Promise<StudentSession | null | { error: true }>;
  refresh(refreshToken: string): Promise<StudentSession | null | { error: true }>;
  /** Saves the student's phone number (no SMS is ever sent to it). */
  setPhone(userId: string, phone: string): Promise<boolean>;
  /** true = allowed. */
  rateLimit(bucket: string, keyHash: string, limit: number, windowSeconds: number): Promise<boolean>;
}

export interface ApiResponse {
  status: number;
  body: Record<string, unknown>;
}

export const ACCOUNT_LIMITS = {
  // A class or a whole mobile network can share one address.
  codePerNetworkPerHour: 200,
  codePerEmailPerHour: 3,
  /** Everyone together: caps what an attack can cost in emails. */
  codeTotalPerHour: 1000,
  verifyPerNetworkPerHour: 600,
  /** One person guessing from one place. */
  verifyPerEmailAndNetworkPerHour: 10,
  /** The same email from many places; high, so others cannot lock its owner out cheaply. */
  verifyPerEmailPerHour: 50,
  refreshPerNetworkPerHour: 1000,
} as const;

const EMAIL = /^[^\s@]{1,64}@[^\s@]{1,190}\.[^\s@]{2,24}$/;
const CODE = /^[0-9]{6,8}$/;

function normaliseEmail(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const email = value.trim().toLowerCase();
  return EMAIL.test(email) && email.length <= 254 ? email : null;
}

/**
 * An Ethiopian mobile number as +2519XXXXXXXX or +2517XXXXXXXX (Ethio telecom
 * and Safaricom). Accepts 09…, 9…, 2519… and +2519…, with spaces or dashes.
 */
export function normalisePhone(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const digits = raw.replace(/[\s-]/g, "");
  const m = /^(?:\+?251|0)?([79]\d{8})$/.exec(digits);
  return m ? `+251${m[1]}` : null;
}

const PHONE_ERROR = { status: 400, body: { error: "Enter your phone number, for example 0911 223344." } };

const TOO_MANY = { status: 429, body: { error: "Too many attempts. Try again later." } };
const UNAVAILABLE = { status: 503, body: { error: AUTH_UNAVAILABLE } };
// The same answer whether or not a code was really sent, so the endpoint does
// not reveal which emails belong to staff.
const CODE_SENT = { status: 202, body: { sent: true, message: "If this email can be used, a code is on its way." } };

export async function handleRequestCode(headers: Headers, body: unknown, deps: AccountDeps, env: Env = process.env): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return { status: 403, body: { error: blocked } };
  const email = normaliseEmail((body as { email?: unknown } | null)?.email);
  if (!email) return { status: 400, body: { error: "Enter a valid email address." } };
  if (!normalisePhone((body as { phone?: unknown } | null)?.phone)) return PHONE_ERROR;

  if (!(await deps.rateLimit("account_code_ip", pseudonym("ip", clientIp(headers), env), ACCOUNT_LIMITS.codePerNetworkPerHour, 3600))) return TOO_MANY;
  if (!(await deps.rateLimit("account_code_email", pseudonym("email", email, env), ACCOUNT_LIMITS.codePerEmailPerHour, 3600))) return TOO_MANY;
  if (!(await deps.rateLimit("account_code_all", "all", ACCOUNT_LIMITS.codeTotalPerHour, 3600))) return TOO_MANY;

  const kind = await deps.accountKind(email);
  if (typeof kind !== "string") return { status: 502, body: { error: "Could not send a code. Try again." } };
  if (kind === "staff") return CODE_SENT;
  if (kind === "none" && !(await deps.createStudent(email))) {
    return { status: 502, body: { error: "Could not send a code. Try again." } };
  }
  const sent = await deps.sendCode(email);
  if (sent === "failed") return { status: 502, body: { error: "Could not send a code. Try again." } };
  // Answering differently here would show which emails are student accounts.
  if (sent === "limited") console.warn("sign-in code not sent: the email service's own limit was reached");
  return CODE_SENT;
}

function sessionBody(session: StudentSession): Record<string, unknown> {
  return {
    access_token: session.access_token,
    refresh_token: session.refresh_token,
    expires_in: session.expires_in,
    user: { id: session.user.id, email: session.user.email },
  };
}

export async function handleVerifyCode(headers: Headers, body: unknown, deps: AccountDeps, env: Env = process.env): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return { status: 403, body: { error: blocked } };
  const email = normaliseEmail((body as { email?: unknown } | null)?.email);
  const code = (body as { code?: unknown } | null)?.code;
  if (!email || typeof code !== "string" || !CODE.test(code.trim())) {
    return { status: 400, body: { error: "Enter the code from the email." } };
  }
  const phone = normalisePhone((body as { phone?: unknown } | null)?.phone);
  if (!phone) return PHONE_ERROR;
  // Narrowest last, and each one only counted when the earlier ones allowed it:
  // someone guessing from one place runs out before touching the owner's limit.
  const ip = clientIp(headers);
  if (!(await deps.rateLimit("account_verify_ip", pseudonym("ip", ip, env), ACCOUNT_LIMITS.verifyPerNetworkPerHour, 3600))) return TOO_MANY;
  if (!(await deps.rateLimit("account_verify_pair", pseudonym("email", `${email}|${ip}`, env), ACCOUNT_LIMITS.verifyPerEmailAndNetworkPerHour, 3600))) return TOO_MANY;
  if (!(await deps.rateLimit("account_verify_email", pseudonym("email", email, env), ACCOUNT_LIMITS.verifyPerEmailPerHour, 3600))) return TOO_MANY;

  const kind = await deps.accountKind(email);
  if (typeof kind !== "string") return UNAVAILABLE;
  if (kind !== "student") return { status: 401, body: { error: "That code is not valid." } };
  const session = await deps.verifyCode(email, code.trim());
  if (session && "error" in session) return UNAVAILABLE;
  if (!session || !session.user.isStudent) return { status: 401, body: { error: "That code is not valid." } };
  // Saved only now that the code proved the email is theirs.
  if (!(await deps.setPhone(session.user.id, phone))) {
    return { status: 502, body: { error: "Could not finish signing in. Try again." } };
  }
  return { status: 200, body: sessionBody(session) };
}

export async function handleRefresh(headers: Headers, body: unknown, deps: AccountDeps, env: Env = process.env): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return { status: 403, body: { error: blocked } };
  const token = (body as { refresh_token?: unknown } | null)?.refresh_token;
  if (typeof token !== "string" || token.length < 10 || token.length > 2048) {
    return { status: 400, body: { error: "A refresh token is required." } };
  }
  if (!(await deps.rateLimit("account_refresh_ip", pseudonym("ip", clientIp(headers), env), ACCOUNT_LIMITS.refreshPerNetworkPerHour, 3600))) return TOO_MANY;
  const session = await deps.refresh(token);
  if (session && "error" in session) return UNAVAILABLE;
  if (!session || !session.user.isStudent) return { status: 401, body: { error: "Sign in again." } };
  return { status: 200, body: sessionBody(session) };
}

/**
 * Real dependencies. [admin] is a service-role client; [makePublicClient]
 * returns a fresh publishable-key client (no stored session) for the user-facing
 * auth calls.
 */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function supabaseAccountDeps(admin: any, makePublicClient: () => any): AccountDeps {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const toSession = (data: any): StudentSession | null => {
    const s = data?.session;
    const u = data?.user ?? s?.user;
    if (!s?.access_token || !s?.refresh_token || !u) return null;
    return {
      access_token: s.access_token,
      refresh_token: s.refresh_token,
      expires_in: s.expires_in ?? 3600,
      user: { id: u.id, email: u.email ?? null, isStudent: u.app_metadata?.account_type === "student" },
    };
  };
  return {
    async accountKind(email) {
      const { data, error } = await admin.rpc("account_kind", { p_email: email });
      if (error || !["none", "student", "staff"].includes(data)) return { error: true };
      return data;
    },
    async createStudent(email) {
      const { error } = await admin.auth.admin.createUser({
        email,
        email_confirm: true,
        app_metadata: { account_type: "student" },
      });
      return !error;
    },
    async sendCode(email) {
      const { error } = await makePublicClient().auth.signInWithOtp({ email, options: { shouldCreateUser: false } });
      if (!error) return "sent";
      return error.status === 429 ? "limited" : "failed";
    },
    async verifyCode(email, code) {
      const { data, error } = await makePublicClient().auth.verifyOtp({ email, token: code, type: "email" });
      if (error) return isTemporaryAuthError(error) ? { error: true } : null;
      return toSession(data);
    },
    async refresh(refreshToken) {
      const { data, error } = await makePublicClient().auth.refreshSession({ refresh_token: refreshToken });
      if (error) return isTemporaryAuthError(error) ? { error: true } : null;
      return toSession(data);
    },
    async setPhone(userId, phone) {
      const { data, error } = await admin.rpc("set_student_phone", { p_user_id: userId, p_phone: phone });
      return !error && data === true;
    },
    async rateLimit(bucket, keyHash, limit, windowSeconds) {
      const { data, error } = await admin.rpc("rate_limit_take", {
        p_bucket: bucket, p_key_hash: keyHash, p_limit: limit, p_window_seconds: windowSeconds,
      });
      // Fail closed for sign-in: a limiter outage must not open brute force.
      return !error && data === true;
    },
  };
}
