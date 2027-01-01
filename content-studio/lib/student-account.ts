/**
 * Student accounts (docs/access-control.md, Decision 064).
 *
 * A student signs up with a name, a phone number and a password. Nothing is
 * sent to the number: whoever signs up with it first holds it, and support
 * frees it for its real owner. Free papers never need an account.
 *
 *   POST /api/account/signup   {name, phone, password} → session tokens
 *   POST /api/account/signin   {phone, password}       → session tokens
 *   POST /api/account/refresh  {refresh_token}         → fresh session tokens
 *   POST /api/account/return                           → session tokens for the
 *        account this phone holds, without the password (Decision 068)
 *   POST /api/account/signout                          → no more of that, until
 *        the next sign-in
 *
 * Each says which phone is asking (X-Device-Id). An account with access works
 * on one phone; the database decides, and only support can release it.
 *
 * Why through the studio server instead of straight to Supabase Auth:
 *   - public sign-up stays OFF; the server creates student accounts with the
 *     admin API and app_metadata.account_type = 'student', which the user
 *     cannot set, so students never receive a studio profile;
 *   - Auth knows each account by a random address that receives no mail, so
 *     no SMS service is needed and a number can move between accounts;
 *   - per-network and per-number rate limits sit in front of Supabase's own.
 */

import { randomUUID } from "node:crypto";
import { AUTH_UNAVAILABLE, deviceHash, isTemporaryAuthError, OTHER_PHONE, supabaseHoldsPhone, type HoldsPhone } from "./access-control.ts";
import { writeBlockedMessage } from "./deployment-mode.ts";
import { clientIp, pseudonym } from "./paper-download.ts";

type Env = Record<string, string | undefined>;
type Failure = { error: true };

export interface StudentSession {
  access_token: string;
  refresh_token: string;
  expires_in: number;
  user: { id: string; isStudent: boolean };
}

export interface AccountDeps {
  /** The Auth address behind a number; null when nobody holds it. */
  login(phone: string): Promise<string | null | Failure>;
  createStudent(password: string): Promise<{ id: string; email: string } | Failure>;
  /** Gives the number to the account; "taken" when someone else has it. */
  register(userId: string, phone: string, name: string, deviceHash: string): Promise<"registered" | "taken" | Failure>;
  /** Undoes createStudent when the number turned out to be taken. */
  removeStudent(userId: string): Promise<void>;
  signIn(email: string, password: string): Promise<StudentSession | null | Failure>;
  /** May this phone hold the account? Moves it here when it has no access yet. */
  claimPhone(userId: string, deviceHash: string): Promise<"ok" | "other_phone" | Failure>;
  holdsPhone: HoldsPhone;
  /** The name the student signed up with; null when it cannot be read. */
  studentName(userId: string): Promise<string | null>;
  endSession(accessToken: string): Promise<void>;
  refresh(refreshToken: string): Promise<StudentSession | null | Failure>;
  /** The account signed in on this phone; null when there is none, or it signed out. */
  returning(deviceHash: string): Promise<{ email: string; phone: string } | null | Failure>;
  /** A session without the password. Only for an account [returning] named. */
  enter(email: string): Promise<StudentSession | Failure>;
  /** Stops [returning] from naming an account on this phone until the next sign-in. */
  forgetPhone(deviceHash: string): Promise<true | Failure>;
  /** true = allowed. */
  rateLimit(bucket: string, keyHash: string, limit: number, windowSeconds: number): Promise<boolean>;
}

export interface ApiResponse {
  status: number;
  body: Record<string, unknown>;
}

export const ACCOUNT_LIMITS = {
  // A class or a whole mobile network can share one address.
  signUpPerNetworkPerHour: 200,
  signUpPerDevicePerDay: 5,
  signInPerNetworkPerHour: 600,
  /** One person guessing from one place. */
  signInPerPhoneAndNetworkPerHour: 10,
  /** The same number from many places; high, so others cannot lock its owner out cheaply. */
  signInPerPhonePerHour: 50,
  refreshPerNetworkPerHour: 1000,
  // Every new installation asks once.
  returnPerNetworkPerHour: 1000,
  returnPerDevicePerHour: 20,
} as const;

export const PASSWORD_MIN = 6;
/** Auth ignores everything after 72 bytes, so longer ones are refused. */
const PASSWORD_MAX_BYTES = 72;

const isError = (v: unknown): v is Failure => typeof v === "object" && v !== null && (v as { error?: unknown }).error === true;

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

function validPassword(raw: unknown): raw is string {
  return typeof raw === "string" && raw.length >= PASSWORD_MIN && Buffer.byteLength(raw) <= PASSWORD_MAX_BYTES;
}

const COMMON = new Set([
  "password", "pass", "passcode", "qwerty", "qwertyuiop", "asdfgh", "asdfghjkl", "zxcvbn", "zxcvbnm", "iloveyou", "welcome", "letmein", "admin",
  "student", "teacher", "school", "exam", "euee", "ethiopia", "ethiopian", "addis", "addisababa", "habesha", "jesus", "football", "arsenal", "chelsea",
  "112233", "123321", "121212", "102030", "159753", "147258", "147258369", "123654",
]);

/**
 * Passwords someone would try first: runs like 123456, repeats, famous words
 * with digits after them, and the student's own number or name. Asked only
 * when signing up, so nobody is locked out of an account they have.
 */
function easyToGuess(password: string, phone: string, name: string): boolean {
  const p = password.toLowerCase();
  if (/^(.{1,3})\1+$/u.test(p)) return true;
  const steps = [...p].slice(1).map((c, i) => c.charCodeAt(0) - p.charCodeAt(i));
  // 9 is followed by 0 on a keypad.
  if (steps.every((d) => d === 1 || d === -9) || steps.every((d) => d === -1 || d === 9)) return true;
  if (/^\d+$/.test(p) && (phone.includes(p) || `0${phone.slice(4)}`.includes(p))) return true;
  const word = p.replace(/\P{L}+$/u, "");
  const plain = p.replaceAll("@", "a").replaceAll("0", "o").replaceAll("$", "s").replace(/\P{L}+$/u, "");
  return [p, word, plain].some((w) => COMMON.has(w)) || (word !== "" && name.toLowerCase().split(" ").includes(word));
}

function validName(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const name = raw.replace(/\s+/g, " ").trim();
  return name.length >= 2 && name.length <= 60 && !/\p{Cc}/u.test(name) ? name : null;
}

const refuse = (status: number, error: string, reason?: string): ApiResponse => ({ status, body: reason ? { error, reason } : { error } });
const PHONE_ERROR = refuse(400, "Enter your phone number, for example 0911 223344.");
const NO_DEVICE = refuse(400, "Update the app, then try again.", "no_device");
const TOO_MANY = refuse(429, "Too many attempts. Try again later.");
const UNAVAILABLE = refuse(503, AUTH_UNAVAILABLE);
const TAKEN = refuse(409, "This number already has an account. Sign in, or message support if the account is not yours.", "number_taken");
// The same for an unknown number and a wrong password.
const WRONG = refuse(401, "The phone number or password is not right.");
const ELSEWHERE = refuse(403, OTHER_PHONE, "other_phone");

/** The name is only shown back to the student, so a missing one is left out. */
function sessionBody(session: StudentSession, name: string | null): Record<string, unknown> {
  return {
    access_token: session.access_token,
    refresh_token: session.refresh_token,
    expires_in: session.expires_in,
    user: { id: session.user.id, ...(name ? { name } : {}) },
  };
}

export async function handleSignUp(headers: Headers, body: unknown, deps: AccountDeps, env: Env = process.env): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return refuse(403, blocked);
  const b = (body ?? {}) as { name?: unknown; phone?: unknown; password?: unknown };
  const name = validName(b.name);
  if (!name) return refuse(400, "Enter your name.");
  const phone = normalisePhone(b.phone);
  if (!phone) return PHONE_ERROR;
  if (!validPassword(b.password)) return refuse(400, `Choose a password of at least ${PASSWORD_MIN} characters.`);
  if (easyToGuess(b.password, phone, name)) return refuse(400, "That password is too easy to guess. Choose another one.");
  const device = deviceHash(headers);
  if (!device) return NO_DEVICE;

  if (!(await deps.rateLimit("account_signup_ip", pseudonym("ip", clientIp(headers), env), ACCOUNT_LIMITS.signUpPerNetworkPerHour, 3600))) return TOO_MANY;

  const held = await deps.login(phone);
  if (isError(held)) return UNAVAILABLE;
  if (held) return TAKEN;
  // Counted after the number was found free: a mistyped number costs nothing.
  if (!(await deps.rateLimit("account_signup_device", device, ACCOUNT_LIMITS.signUpPerDevicePerDay, 86400))) return TOO_MANY;

  const created = await deps.createStudent(b.password);
  if (isError(created)) return UNAVAILABLE;
  const registered = await deps.register(created.id, phone, name, device);
  if (registered !== "registered") {
    await deps.removeStudent(created.id);
    return registered === "taken" ? TAKEN : UNAVAILABLE;
  }
  const session = await deps.signIn(created.email, b.password);
  if (!session || isError(session)) return refuse(503, "Your account is ready. Sign in with your phone number and password.", "sign_in");
  return { status: 201, body: sessionBody(session, name) };
}

export async function handleSignIn(headers: Headers, body: unknown, deps: AccountDeps, env: Env = process.env): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return refuse(403, blocked);
  const b = (body ?? {}) as { phone?: unknown; password?: unknown };
  const phone = normalisePhone(b.phone);
  if (!phone) return PHONE_ERROR;
  if (typeof b.password !== "string" || !b.password) return refuse(400, "Enter your password.");
  const device = deviceHash(headers);
  if (!device) return NO_DEVICE;
  // Narrowest last, and each one only counted when the earlier ones allowed it:
  // someone guessing from one place runs out before touching the owner's limit.
  const ip = clientIp(headers);
  if (!(await deps.rateLimit("account_signin_ip", pseudonym("ip", ip, env), ACCOUNT_LIMITS.signInPerNetworkPerHour, 3600))) return TOO_MANY;
  if (!(await deps.rateLimit("account_signin_pair", pseudonym("phone", `${phone}|${ip}`, env), ACCOUNT_LIMITS.signInPerPhoneAndNetworkPerHour, 3600))) return TOO_MANY;
  if (!(await deps.rateLimit("account_signin_phone", pseudonym("phone", phone, env), ACCOUNT_LIMITS.signInPerPhonePerHour, 3600))) return TOO_MANY;

  const email = await deps.login(phone);
  if (isError(email)) return UNAVAILABLE;
  if (!email || !validPassword(b.password)) return WRONG;
  const session = await deps.signIn(email, b.password);
  if (isError(session)) return UNAVAILABLE;
  if (!session || !session.user.isStudent) return WRONG;

  const claim = await deps.claimPhone(session.user.id, device);
  if (claim !== "ok") {
    await deps.endSession(session.access_token);
    return isError(claim) ? UNAVAILABLE : ELSEWHERE;
  }
  return { status: 200, body: sessionBody(session, await deps.studentName(session.user.id)) };
}

export async function handleRefresh(headers: Headers, body: unknown, deps: AccountDeps, env: Env = process.env): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return refuse(403, blocked);
  const token = (body as { refresh_token?: unknown } | null)?.refresh_token;
  if (typeof token !== "string" || token.length < 10 || token.length > 2048) return refuse(400, "A refresh token is required.");
  if (!(await deps.rateLimit("account_refresh_ip", pseudonym("ip", clientIp(headers), env), ACCOUNT_LIMITS.refreshPerNetworkPerHour, 3600))) return TOO_MANY;
  const session = await deps.refresh(token);
  if (isError(session)) return UNAVAILABLE;
  if (!session || !session.user.isStudent) return refuse(401, "Sign in again.");
  const device = deviceHash(headers);
  const holds = device ? await deps.holdsPhone(session.user.id, device) : false;
  // The refresh token was just used up, so the new one must reach the phone
  // even when this check cannot answer; every request asks it again.
  if (holds === false) {
    await deps.endSession(session.access_token);
    return ELSEWHERE;
  }
  return { status: 200, body: sessionBody(session, await deps.studentName(session.user.id)) };
}

/**
 * Signs the phone's own account back in, after a reinstall or a lost session.
 * The id Android gives the app on this phone is the proof: it is long and
 * random, other apps cannot read it, and it already decides which phone may
 * use an account. Support releasing the phone ends it.
 */
export async function handleReturn(headers: Headers, deps: AccountDeps, env: Env = process.env): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return refuse(403, blocked);
  const device = deviceHash(headers);
  if (!device) return NO_DEVICE;
  if (!(await deps.rateLimit("account_return_ip", pseudonym("ip", clientIp(headers), env), ACCOUNT_LIMITS.returnPerNetworkPerHour, 3600))) return TOO_MANY;
  if (!(await deps.rateLimit("account_return_device", device, ACCOUNT_LIMITS.returnPerDevicePerHour, 3600))) return TOO_MANY;
  const account = await deps.returning(device);
  if (isError(account)) return UNAVAILABLE;
  if (!account) return refuse(404, "Sign in with your phone number and password.", "no_account");
  const session = await deps.enter(account.email);
  if (isError(session)) return UNAVAILABLE;
  if (!session.user.isStudent) {
    await deps.endSession(session.access_token);
    return WRONG;
  }
  const body = sessionBody(session, await deps.studentName(session.user.id));
  return { status: 200, body: { ...body, user: { ...(body.user as object), phone: account.phone } } };
}

/** The phone itself has already forgotten the account; this keeps it from coming back. */
export async function handleSignOut(headers: Headers, deps: AccountDeps, env: Env = process.env): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return refuse(403, blocked);
  const device = deviceHash(headers);
  if (!device) return NO_DEVICE;
  if (!(await deps.rateLimit("account_signout_ip", pseudonym("ip", clientIp(headers), env), ACCOUNT_LIMITS.returnPerNetworkPerHour, 3600))) return TOO_MANY;
  return isError(await deps.forgetPhone(device)) ? UNAVAILABLE : { status: 200, body: { signed_out: true } };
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
      user: { id: u.id, isStudent: u.app_metadata?.account_type === "student" },
    };
  };
  return {
    async login(phone) {
      const { data, error } = await admin.rpc("student_login", { p_phone: phone });
      if (error || (data !== null && typeof data !== "string")) return { error: true };
      return data;
    },
    async createStudent(password) {
      const email = `${randomUUID()}@students.invalid`;
      const { data, error } = await admin.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        app_metadata: { account_type: "student" },
      });
      return error || !data?.user?.id ? { error: true } : { id: data.user.id, email };
    },
    async register(userId, phone, name, hash) {
      const { data, error } = await admin.rpc("register_student", { p_user_id: userId, p_phone: phone, p_name: name, p_device_hash: hash });
      return !error && (data === "registered" || data === "taken") ? data : { error: true };
    },
    async removeStudent(userId) {
      const { error } = await admin.auth.admin.deleteUser(userId);
      if (error) console.warn("an unused student account could not be removed");
    },
    async signIn(email, password) {
      const { data, error } = await makePublicClient().auth.signInWithPassword({ email, password });
      if (error) return isTemporaryAuthError(error) ? { error: true } : null;
      return toSession(data);
    },
    async claimPhone(userId, hash) {
      const { data, error } = await admin.rpc("claim_student_phone", { p_user_id: userId, p_device_hash: hash });
      return !error && (data === "ok" || data === "other_phone") ? data : { error: true };
    },
    holdsPhone: supabaseHoldsPhone(admin),
    async studentName(userId) {
      try {
        const { data, error } = await admin.from("student_accounts").select("name").eq("user_id", userId).maybeSingle();
        return !error && typeof data?.name === "string" ? data.name : null;
      } catch {
        return null; // never a reason to refuse a sign-in
      }
    },
    async endSession(accessToken) {
      const { error } = await admin.auth.admin.signOut(accessToken, "local");
      if (error) console.warn("a refused session could not be ended");
    },
    async refresh(refreshToken) {
      const { data, error } = await makePublicClient().auth.refreshSession({ refresh_token: refreshToken });
      if (error) return isTemporaryAuthError(error) ? { error: true } : null;
      return toSession(data);
    },
    async returning(hash) {
      const { data, error } = await admin.rpc("returning_student", { p_device_hash: hash });
      if (error || !Array.isArray(data)) return { error: true };
      if (data.length === 0) return null;
      const { email, phone } = data[0];
      return typeof email === "string" && typeof phone === "string" ? { email, phone } : { error: true };
    },
    async enter(email) {
      // Makes the link and uses it here; nothing is sent to anyone.
      const { data, error } = await admin.auth.admin.generateLink({ type: "magiclink", email });
      const token_hash = data?.properties?.hashed_token;
      if (error || typeof token_hash !== "string") return { error: true };
      const entered = await makePublicClient().auth.verifyOtp({ token_hash, type: "magiclink" });
      return (entered.error ? null : toSession(entered.data)) ?? { error: true };
    },
    async forgetPhone(hash) {
      const { error } = await admin.rpc("forget_student_phone", { p_device_hash: hash });
      return error ? { error: true } : true;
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
