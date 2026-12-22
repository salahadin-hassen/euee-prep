/**
 * Content-Security-Policy for the studio (docs/security-review.md, S-6).
 * Sent as Content-Security-Policy-Report-Only for now: browsers report what
 * it would block to /api/csp-report and block nothing. Enforce it only after
 * a preview deployment has run through sign-in, upload, extraction, review
 * and publish with no reports.
 */
export function buildCsp(supabaseUrl: string | undefined): string {
  let supabase = "https://*.supabase.co";
  let supabaseWs = "wss://*.supabase.co";
  try {
    if (supabaseUrl) {
      const host = new URL(supabaseUrl).host;
      supabase = `https://${host}`;
      supabaseWs = `wss://${host}`;
    }
  } catch {
    // Fall back to any Supabase project.
  }
  return [
    "default-src 'self'",
    // Next.js inlines its bootstrap scripts. Removing 'unsafe-inline' needs
    // per-request nonces, which turns every page into a dynamic render.
    "script-src 'self' 'unsafe-inline'",
    // React style={{...}} attributes are inline styles.
    "style-src 'self' 'unsafe-inline'",
    // Signed storage URLs, blob: previews of a chosen image, data: images.
    `img-src 'self' data: blob: ${supabase}`,
    "font-src 'self' data:",
    // Sign-in, direct PDF uploads and signed-URL downloads.
    `connect-src 'self' ${supabase} ${supabaseWs}`,
    // pdf.js runs /pdf.worker.min.mjs.
    "worker-src 'self' blob:",
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    "frame-ancestors 'none'",
    "report-uri /api/csp-report",
  ].join("; ");
}
