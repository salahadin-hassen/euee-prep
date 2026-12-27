/**
 * What must never be committed to this public repository: exam scans, built
 * packs, question banks, signing keys and credentials
 * (docs/content-security-audit.md, C-1; docs/production-hardening.md).
 *
 * Shared by tests/repo-hygiene.test.ts (the current tree) and
 * scripts/repo-guard.ts (every file a pull request's commits add, so a scan
 * added in one commit and deleted in the next is still caught).
 */

/** Scans, archives, databases, office documents and key files. */
export const FORBIDDEN_TYPES =
  /\.(pdf|zip|7z|rar|tar|gz|tgz|sqlite3?|db|djvu|tiff?|heic|docx?|odt|rtf|pptx?|xlsx?|csv|tsv|epub|jks|keystore|p12|pem|key)$/i;

/** Images are allowed only where the app's own icons and art live. */
const IMAGE = /\.(png|jpe?g|webp|gif|bmp|svg|avif)$/i;
const IMAGE_FOLDERS = [
  /^assets\/subjects\/[a-z]+\.webp$/, // the subject icons
  /^assets\/brand\/ibex(-gold)?\.webp$/, // the logo
  /^admin\/app\/icon\.svg$/, // the admin site's tab icon
  /^content-studio\/app\/icon\.svg$/, // the studio's
  /^content-studio\/public\/(ibex|subjects\/[a-z]+)\.webp$/, // the logo and subject icons again
  /^android\/app\/src\/main\/res\//,
  /^ios\/Runner\/Assets\.xcassets\//,
  /^macos\/Runner\/Assets\.xcassets\//,
  /^web\//,
  /^tools\/icon\//,
];

/** Names that only the paper pipeline produces, and environment files. */
const PIPELINE_NAMES = /(^|\/)(content-pack\.json|content-pack\.sig|review\.html)$|(^|\/)euee-papers-[^/]+\//;
/** Text of notes, mind maps or flashcards: titles and counts only may be public. */
const FREE_TEXT_FOLDER = /^assets\/trial\/(?!\.gitkeep$)/;
const NOTES_FOLDER = /^assets\/notes\//;
const NOTE_TEXT = /"(intro|sections|map|cards|blocks|facts)"\s*:/;
const ENV_FILE = /(^|\/)\.env(\.[^/]*)?$/;
const ENV_EXAMPLE = /(^|\/)\.env\.example$/;
const KEY_PROPERTIES = /(^|\/)key\.properties$/;

const MAX_QUESTION_FIELDS = 10;

/**
 * Credential shapes. Each is assembled from pieces so this file does not
 * match its own patterns. Publishable (anon) keys are public by design and
 * are not listed; a legacy anon JWT would match the JWT rule, which is
 * deliberate: nothing in this repository needs one.
 */
export const SECRET_PATTERNS: ReadonlyArray<readonly [RegExp, string]> = [
  [new RegExp("ey" + "J[A-Za-z0-9_-]{20,}\\.[A-Za-z0-9_-]{20,}\\.[A-Za-z0-9_-]{10,}"), "JWT (Supabase key or session)"],
  [new RegExp("sb_" + "secret_[A-Za-z0-9_-]{10,}"), "Supabase secret key"],
  [new RegExp("-----BEGIN [A-Z ]*" + "PRIVATE KEY-----"), "private key"],
  [new RegExp("gh[pousr]_" + "[A-Za-z0-9]{30,}|github_" + "pat_[A-Za-z0-9_]{30,}"), "GitHub token"],
  [new RegExp("AK" + "IA[0-9A-Z]{16}"), "AWS access key"],
  [new RegExp("GOC" + "SPX-[A-Za-z0-9_-]{20,}"), "Google OAuth client secret"],
  [new RegExp("AI" + "za[0-9A-Za-z_-]{35}"), "Google API key"],
  [new RegExp("\\bsk" + "-(ant-|proj-|live_)?[A-Za-z0-9_-]{24,}"), "API secret key"],
  [new RegExp("postgres(ql)?://[^:\\s/]+:[^@\\s]{6,}" + "@(?!localhost|127\\.0\\.0\\.1)"), "database URL with a password"],
  [new RegExp("xox" + "[baprs]-[A-Za-z0-9-]{10,}"), "Slack token"],
];

/** Why a path (and, for text, its content) may not be committed, or null. */
export function forbiddenReason(path: string, text?: string): string | null {
  if (FORBIDDEN_TYPES.test(path)) return "scan, archive, database, document or key file";
  if (PIPELINE_NAMES.test(path)) return "paper pipeline output";
  if (FREE_TEXT_FOLDER.test(path)) return "text of the free notes (it ships in the app, not in this repository)";
  if (NOTES_FOLDER.test(path) && text !== undefined && NOTE_TEXT.test(text)) return "text of notes, where only titles belong";
  if (ENV_FILE.test(path) && !ENV_EXAMPLE.test(path)) return "environment file";
  if (KEY_PROPERTIES.test(path)) return "signing key properties";
  if (IMAGE.test(path) && !IMAGE_FOLDERS.some((re) => re.test(path))) {
    return "image outside the app's icon folders (could be a scan or diagram)";
  }
  if (text !== undefined) {
    // Any kind of text file: a question bank pasted into .sql or .dart is still one.
    const fields = (text.match(/["'](prompt|question_text|correct_choice_index)["']\s*:/g) ?? []).length;
    if (fields > MAX_QUESTION_FIELDS) return `holds ${fields} question fields`;
    const secret = secretKind(text);
    if (secret) return `contains a ${secret}`;
  }
  return null;
}

/** The first credential shape found in text, or null. Never returns the match. */
export function secretKind(text: string): string | null {
  for (const [pattern, what] of SECRET_PATTERNS) {
    if (pattern.test(text)) return what;
  }
  return null;
}

/** Content sniffing: a scan renamed to .txt is still a scan. */
export function binaryKind(bytes: Uint8Array): string | null {
  const starts = (sig: number[]) => sig.every((b, i) => bytes[i] === b);
  if (starts([0x25, 0x50, 0x44, 0x46, 0x2d])) return "PDF document";
  if (starts([0x50, 0x4b, 0x03, 0x04])) return "ZIP archive";
  if (starts([0x1f, 0x8b])) return "gzip archive";
  if (starts([0x37, 0x7a, 0xbc, 0xaf, 0x27, 0x1c])) return "7z archive";
  if (starts([0xff, 0xd8, 0xff])) return "JPEG image";
  if (starts([0x89, 0x50, 0x4e, 0x47])) return "PNG image";
  if (starts([0x47, 0x49, 0x46, 0x38])) return "GIF image";
  if (starts([0x52, 0x49, 0x46, 0x46]) && [0x57, 0x45, 0x42, 0x50].every((b, i) => bytes[i + 8] === b)) return "WebP image";
  if (starts([0x49, 0x49, 0x2a, 0x00]) || starts([0x4d, 0x4d, 0x00, 0x2a])) return "TIFF image";
  if (starts([0x53, 0x51, 0x4c, 0x69, 0x74, 0x65])) return "SQLite database";
  return null;
}
