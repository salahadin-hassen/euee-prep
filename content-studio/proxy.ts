import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server.js";
import { signInStep } from "./lib/auth/staff.ts";
import { readOnlyRejection } from "./lib/deployment-mode.ts";

export async function proxy(request: NextRequest) {
  // Previews share production Supabase: refuse anything that could write,
  // server actions included, before touching Supabase at all.
  const blocked = readOnlyRejection(request.method, request.nextUrl.pathname);
  if (blocked) return blocked;

  let response = NextResponse.next({ request });

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,
    {
      cookies: {
        getAll() {
          return request.cookies.getAll();
        },
        setAll(cookiesToSet) {
          cookiesToSet.forEach(({ name, value }) => request.cookies.set(name, value));
          response = NextResponse.next({ request });
          cookiesToSet.forEach(({ name, value, options }) =>
            response.cookies.set(name, value, options),
          );
        },
      },
    },
  );

  // Password and authenticator code: only both together count as signed in.
  const signedIn = await signInStep(supabase) === "done";
  const pathname = request.nextUrl.pathname;
  const isProtected = pathname === "/papers" || pathname.startsWith("/papers/");

  if (!signedIn && isProtected) {
    const url = request.nextUrl.clone();
    url.pathname = "/login";
    url.search = "";
    url.searchParams.set("next", pathname + request.nextUrl.search);
    return redirectKeepingSession(url, response);
  }

  if (signedIn && pathname === "/login") {
    return redirectKeepingSession(new URL("/papers", request.url), response);
  }

  return response;
}

/** A redirect carrying the cookies Supabase just refreshed, or the new session is lost. */
function redirectKeepingSession(url: URL, from: NextResponse): NextResponse {
  const redirect = NextResponse.redirect(url);
  from.cookies.getAll().forEach((cookie) => redirect.cookies.set(cookie));
  return redirect;
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)"],
};
