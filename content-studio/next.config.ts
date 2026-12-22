import type { NextConfig } from "next";
import { buildCsp } from "./lib/csp.ts";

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
  async headers() {
    return [{ source: "/:path*", headers: securityHeaders }];
  },
};

export default nextConfig;
