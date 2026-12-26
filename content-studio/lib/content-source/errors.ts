/**
 * Errors from the content source (docs/content-pipeline.md).
 *
 * Every failure is one of a few kinds the studio can explain to an admin.
 * Messages never contain a credential: anything that might (a provider's
 * response text, an exception from fetch) goes through `redact` first, and
 * response bodies are never included at all.
 */

export type ContentSourceErrorKind =
  | "not_configured" // no source set up for this deployment
  | "invalid_request" // bad commit SHA, path or paper key
  | "unauthorized" // the credential was refused
  | "forbidden" // the credential works but may not read this
  | "not_found" // no such commit or file (GitHub also says this when access is missing)
  | "rate_limited"
  | "timeout"
  | "unavailable" // network failure or a 5xx
  | "invalid_response" // the provider answered with something unexpected
  | "integrity"; // content does not match the manifest

const RETRYABLE: ReadonlySet<ContentSourceErrorKind> = new Set(["timeout", "unavailable"]);

export class ContentSourceError extends Error {
  readonly kind: ContentSourceErrorKind;
  /** Seconds until a rate limit resets, when the provider said. */
  readonly retryAfterSeconds: number | null;

  constructor(kind: ContentSourceErrorKind, message: string, retryAfterSeconds: number | null = null) {
    super(message);
    this.name = "ContentSourceError";
    this.kind = kind;
    this.retryAfterSeconds = retryAfterSeconds;
  }

  get retryable(): boolean {
    return RETRYABLE.has(this.kind);
  }
}

const TOKEN_SHAPES = [
  /gh[pousr]_[A-Za-z0-9]{20,}/g,
  /github_pat_[A-Za-z0-9_]{20,}/g,
  /eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}/g, // JWTs, including GitHub App JWTs
  /-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z ]*PRIVATE KEY-----/g,
  /(authorization|bearer|token)(["'\s:=]+)[A-Za-z0-9._~+/=-]{8,}/gi,
];

/** Removes known secrets and anything shaped like a token. */
export function redact(text: string, secrets: readonly string[] = []): string {
  let out = text;
  for (const secret of secrets) {
    if (secret && secret.length >= 6) out = out.split(secret).join("[redacted]");
  }
  for (const shape of TOKEN_SHAPES) {
    out = out.replace(shape, (match, ...groups) =>
      typeof groups[0] === "string" && typeof groups[1] === "string" && /^(authorization|bearer|token)$/i.test(groups[0])
        ? `${groups[0]}${groups[1]}[redacted]`
        : "[redacted]",
    );
  }
  return out;
}

/** A message safe to show an admin, for any thrown value. */
export function describeSourceError(error: unknown): string {
  if (error instanceof ContentSourceError) return redact(error.message);
  return "The content source failed unexpectedly.";
}
