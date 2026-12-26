import type { NextConfig } from "next";
import { buildCsp } from "./lib/csp.ts";
import { SERVER_ACTION_BODY_LIMIT } from "./lib/upload-limits.ts";

const securityHeaders = [
  { key: "X-Frame-Options", value: "DENY" },
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
  { key: "Strict-Transport-Security", value: "max-age=31536000; includeSubDomains" },
  { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=()" },
  // Report-only until a preview deployment shows no violations (lib/csp.ts).
  {
    key: "Content-Security-Policy-Report-Only",
    value: buildCsp(process.env.NEXT_PUBLIC_SUPABASE_URL),
  },
];

const nextConfig: NextConfig = {
  reactStrictMode: true,
  // Next.js stops at 1 MB otherwise, before our own size messages.
  experimental: { serverActions: { bodySizeLimit: SERVER_ACTION_BODY_LIMIT } },
  // Pages the studio had until Decision 058: bookmarks and old invitation emails.
  async redirects() {
    return ["/projects", "/admin", "/reviewer"].flatMap((old) => [old, `${old}/:path*`]).map((source) => ({ source, destination: "/papers", permanent: false }));
  },
  async headers() {
    return [{ source: "/:path*", headers: securityHeaders }];
  },
};

export default nextConfig;
