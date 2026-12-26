# Content Studio architecture

A Next.js app under `content-studio/`. It shares the repository with the Flutter app and imports none of its code. What it does for a person is in its [README](../content-studio/README.md).

| Piece | Where |
|---|---|
| Which paper the files are, and what is wrong with them | `lib/paper-files.ts`, `lib/content-pipeline/quality.ts` |
| What a correction changes, and what it may not | `lib/paper-changes.ts` |
| Reading the live paper, checking, publishing | `lib/publish-pack.ts` |
| The pack format students' phones read | `lib/export-pack.ts` |
| Pages and the two server actions | `app/(studio)/papers/` |
| The app's server | `app/api/` |

## Who may do what

- `proxy.ts` refreshes the session and sends signed-out visitors to sign in. The layout and each server action check for an owner or admin again. Row-level security on `published_papers` and its storage bucket is the real boundary.
- The browser gets only the publishable key.
- Every publish is written to `content_audit_log` by a trigger, with who did it. The admin site's History shows it.

## Tables without a page

Projects, questions, reviewers, assignments and source imports were the older way of making a paper inside the studio (Decision 058). Their tables, functions and tests stay, so nothing in the database had to change; no page uses them.
