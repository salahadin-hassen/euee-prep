/**
 * Vercel refuses a request body over 4.5 MB before our code runs, and Next.js
 * refuses a server action over next.config.ts's bodySizeLimit (4 MB). A file
 * travels with form fields around it, so its own limit is lower.
 */
/** A paper and all its pictures. The largest paper so far is 0.2 MB. */
export const MAX_UPLOAD_BYTES = 3.5 * 1024 * 1024;
export const MAX_IMPORT_BYTES = 2 * 1024 * 1024;
export const SERVER_ACTION_BODY_LIMIT = "4mb";
