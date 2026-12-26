/**
 * A stand-in for Supabase and the app's server, for local runs only: signs in
 * one made-up administrator and passes each call to a real PostgreSQL with
 * every migration applied, as the role and person in the token, the way
 * Supabase does. Tokens are not signed and the code is always 123456.
 */
import { execFile } from "node:child_process";
import { createServer, type IncomingMessage } from "node:http";
import { promisify } from "node:util";

const run = promisify(execFile);
const PG = (process.env.LOCAL_PSQL ?? "").split(" ");
const PORT = Number(process.env.LOCAL_PORT ?? 54399);
const PEOPLE: Record<string, { id: string; password: string }> = {
  "owner@example.test": { id: "00000000-0000-4000-8000-0000000000a1", password: "practice" },
  "reviewer@example.test": { id: "00000000-0000-4000-8000-0000000000a2", password: "practice" },
};
const factors = new Map<string, { id: string; status: string; factor_type: "totp" }[]>();

const lit = (v: unknown): string => (v === null || v === undefined ? "null" : `'${String(typeof v === "object" ? JSON.stringify(v) : v).replaceAll("'", "''")}'`);
const word = (v: string) => { if (!/^[a-z_]+$/.test(v)) throw new Error("bad name"); return v; };

async function sql(query: string, who: { sub?: string; aal?: string; role: string }): Promise<{ data?: unknown; error?: { code: string; message: string } }> {
  const set = `set role ${word(who.role)}; select set_config('request.jwt.claim.sub', ${lit(who.sub ?? "")}, false), set_config('request.jwt.claim.role', ${lit(who.role)}, false), set_config('request.jwt.claim.aal', ${lit(who.aal ?? "")}, false) \\g /dev/null\n`;
  const child = run(PG[0], [...PG.slice(1), "-At", "-v", "VERBOSITY=verbose"], { maxBuffer: 32e6 });
  child.child.stdin!.end(`${set}${query};\n`);
  try {
    const out = (await child).stdout.trim();
    return { data: out ? JSON.parse(out.split("\n").at(-1)!) : null };
  } catch (e) {
    const m = /ERROR:\s+([0-9A-Z]{5}): (.*)/.exec((e as { stderr?: string }).stderr ?? "");
    return { error: { code: m?.[1] ?? "XX000", message: m?.[2] ?? String(e) } };
  }
}

const token = (sub: string, aal: string) =>
  [{ alg: "none", typ: "JWT" }, { sub, aal, role: "authenticated", session_id: sub, exp: Math.floor(Date.now() / 1000) + 3600, amr: [] }]
    .map((p) => Buffer.from(JSON.stringify(p)).toString("base64url")).join(".") + ".bG9jYWw";
const claims = (r: IncomingMessage) => {
  try { return JSON.parse(Buffer.from((r.headers.authorization ?? "").split(".")[1], "base64url").toString()) as { sub: string; aal: string }; } catch { return null; }
};
const user = (sub: string) => ({ id: sub, aud: "authenticated", role: "authenticated", email: Object.entries(PEOPLE).find((p) => p[1].id === sub)?.[0], factors: factors.get(sub) ?? [], app_metadata: {}, user_metadata: {}, created_at: "2026-01-01T00:00:00Z" });
const session = (sub: string, aal: string) => ({ access_token: token(sub, aal), refresh_token: `${sub}.${aal}`, token_type: "bearer", expires_in: 3600, expires_at: Math.floor(Date.now() / 1000) + 3600, user: user(sub) });

async function answer(r: IncomingMessage, raw: string): Promise<[number, unknown]> {
  const url = new URL(r.url!, "http://local");
  const path = url.pathname;
  const me = claims(r);
  const body = raw && r.headers["content-type"]?.includes("json") ? JSON.parse(raw) : {};
  const as = { role: me ? "authenticated" : "anon", sub: me?.sub, aal: me?.aal };

  if (path === "/auth/v1/token") {
    if (body.refresh_token) { const [sub, aal] = body.refresh_token.split("."); return [200, session(sub, aal)]; }
    const p = PEOPLE[body.email];
    return p && p.password === body.password ? [200, session(p.id, "aal1")] : [400, { code: 400, error_code: "invalid_credentials", msg: "Invalid login credentials" }];
  }
  if (path === "/auth/v1/user") return me ? [200, user(me.sub)] : [401, { msg: "no" }];
  if (path === "/auth/v1/logout") return [204, null];
  if (path.startsWith("/auth/v1/factors") && me) {
    const mine = factors.get(me.sub) ?? [];
    const id = path.split("/")[4];
    if (r.method === "DELETE") { factors.set(me.sub, mine.filter((f) => f.id !== id)); return [200, { id }]; }
    if (!id) {
      const f = { id: crypto.randomUUID(), status: "unverified", factor_type: "totp" as const };
      factors.set(me.sub, [...mine, f]);
      const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="10" height="10" fill="#fff"/><path d="M1 1h3v3H1zM6 1h3v3H6zM1 6h3v3H1zM6 6h1v1H6zM8 8h1v1H8z"/></svg>`;
      return [200, { ...f, type: "totp", totp: { qr_code: svg, secret: "PRACTICEONLY", uri: "otpauth://totp/practice" } }];
    }
    if (path.endsWith("/challenge")) return [200, { id: crypto.randomUUID(), type: "totp", expires_at: Math.floor(Date.now() / 1000) + 300 }];
    if (path.endsWith("/verify")) {
      if (body.code !== "123456") return [422, { code: 422, error_code: "mfa_verification_failed", msg: "Invalid TOTP code entered" }];
      for (const f of mine) if (f.id === id) f.status = "verified";
      return [200, session(me.sub, "aal2")];
    }
  }
  if (path.startsWith("/rest/v1/rpc/")) {
    const args = Object.entries(body).map(([k, v]) => `${word(k)} => ${lit(v)}`).join(", ");
    const { data, error } = await sql(`select to_json(public.${word(path.split("/")[4])}(${args}))`, as);
    return error ? [error.code === "42501" ? 403 : 400, error] : [200, data];
  }
  if (path === "/rest/v1/note_packs") {
    const q = r.method === "GET" ? `select coalesce(json_agg(n), '[]') from public.note_packs n where subject_slug = ${lit(url.searchParams.get("subject_slug")?.slice(3))}`
      : `with x as (insert into public.note_packs (subject_slug, version, size_bytes, unit_count) values (${[body.subject_slug, body.version, body.size_bytes, body.unit_count].map(lit).join(", ")}) returning 1) select json_agg(x) from x`;
    const { data, error } = await sql(q, as);
    return error ? [403, error] : [r.method === "GET" ? 200 : 201, data];
  }
  if (path.startsWith("/storage/v1/object/published-papers/")) return me?.aal ? [200, { Id: "1", Key: path.slice(19) }] : [403, {}];

  // The app's server.
  if (path === "/api/published-papers") {
    const { data } = await sql("select json_build_object('papers', (select json_agg(json_build_object('pack_id', pack_id, 'access', public.paper_tier(pack_id))) from public.published_papers where pack_id not in (select content_id from public.content_hidden)))", { role: "service_role" });
    return [200, data];
  }
  if (path === "/api/notes") return [200, { notes: [] }];
  if (path === "/api/purchases/product") return [process.env.LOCAL_BREAK === "buying" ? 500 : 200, {}];
  return [404, { message: `not in the stand-in: ${r.method} ${path}` }];
}

createServer(async (req, res) => {
  const parts: Buffer[] = [];
  for await (const p of req) parts.push(p as Buffer);
  const [status, body] = await answer(req, Buffer.concat(parts).toString()).catch((e) => [500, { message: String(e) }] as [number, unknown]);
  if (status >= 400) console.error(req.method, req.url, status);
  res.writeHead(status, { "content-type": "application/json" }).end(body === null && status === 204 ? undefined : JSON.stringify(body));
}).listen(PORT, "127.0.0.1", () => console.log(`stand-in on ${PORT}`));
