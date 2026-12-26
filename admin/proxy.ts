import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";
import { sessionCookie, supabaseEnv } from "./lib/session";
import { writesAllowed } from "./lib/writes";

/** Scripts run only with this request's own nonce. */
function policy(nonce: string): string {
  const dev = process.env.NODE_ENV === "development" ? " 'unsafe-eval'" : "";
  return [
    "default-src 'none'",
    `script-src 'self' 'nonce-${nonce}' 'strict-dynamic'${dev}`,
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' data:",
    "font-src 'self'",
    "connect-src 'self'",
    "form-action 'self'",
    "base-uri 'none'",
    "frame-ancestors 'none'",
  ].join("; ");
}

export async function proxy(request: NextRequest) {
  if (request.method !== "GET" && request.method !== "HEAD" && !writesAllowed()) {
    return new NextResponse("This copy of the admin site is read-only.", { status: 403 });
  }

  const csp = policy(crypto.randomUUID().replaceAll("-", ""));
  const next = () => {
    const headers = new Headers(request.headers);
    headers.set("Content-Security-Policy", csp);
    return NextResponse.next({ request: { headers } });
  };
  let response = next();

  const supabase = createServerClient(...supabaseEnv(), {
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll(list) {
        for (const { name, value } of list) request.cookies.set(name, value);
        response = next();
        for (const { name, value, options } of list) response.cookies.set(name, value, sessionCookie(options));
      },
    },
  });
  const { data: { user } } = await supabase.auth.getUser();
  const { data: level } = user ? await supabase.auth.mfa.getAuthenticatorAssuranceLevel() : { data: null };
  const done = level?.currentLevel === "aal2";
  const signIn = request.nextUrl.pathname === "/sign-in";

  if (done === signIn) {
    const redirect = NextResponse.redirect(new URL(done ? "/" : "/sign-in", request.url));
    for (const cookie of response.cookies.getAll()) redirect.cookies.set(cookie);
    return redirect;
  }
  response.headers.set("Content-Security-Policy", csp);
  response.headers.set("Cache-Control", "no-store");
  return response;
}

export const config = { matcher: ["/((?!_next/static|_next/image|icon\\.).*)"] };
