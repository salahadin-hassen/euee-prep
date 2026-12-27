# The admin site

`admin/` is where the founder runs EUEE Prep: payments, students, content, health, settings and the history of every change (Decision 056). It replaces the studio's payments, notes and operations pages. The studio (`content-studio/`) stays for two things: it is the server the app talks to, and it is where a paper is read, added or corrected (Decision 058).

Live since 26 December 2026 at https://euee-prep-admin.vercel.app (Vercel project `euee-prep-admin`), with every migration up to `20261229000000_studio_fixes.sql` applied.

## Pages

| Page | What it is for |
|---|---|
| Home | What needs doing, most urgent first; sales, new students and downloads for 30 days |
| Payments | Find, approve, reject and refund; what was expected, what the student says and what the bank says, side by side; a spreadsheet of sales and refunds |
| Students | Find by email or phone, see their payments, give or remove free access |
| Content | Make a paper free or paid, hide a paper or notes, publish a subject's notes, downloads per item |
| Health | The app's server asked the questions the app asks, the payment checker, errors reported by the app, refused downloads, database size |
| Settings | Price, payment accounts, the automatic check, who is an administrator |
| History | Every decision and change, with who and when. It cannot be edited |

Not here: editing questions, publishing papers (both need the review and rights steps in the studio), changing who is an administrator (Supabase), and which student downloaded what. Downloads are counted without knowing who made them.

## Who gets in

1. Email and password of an owner or admin account.
2. A 6-digit code from an authenticator app. The first sign-in sets it up. **Do that right after deploying**: until it is set up, the password alone could set it up.

The database asks for both steps (`require_payment_admin`, `is_verified_admin`), so a stolen password reads and changes nothing, on the site or against the API. The studio asks for the same code, and the database for papers too (`20270101000000_papers_second_step.sql`). The authenticator is linked here only. The site holds only the public key and refuses to start with the secret one. The sign-in lives in cookies that scripts cannot read and ends after 12 hours without a visit. Only the production deployment can change anything or sign in.

Lost the authenticator phone: in Supabase, Authentication, Users, open the account and remove its MFA factor. The next sign-in sets up a new one.

## Hiding

`content_hidden` takes a paper or a subject's notes out of the app's list and refuses the download. Phones that already have it keep it. If the server cannot read the list of hidden content, it refuses downloads instead of serving something hidden.

## Error reports

The app sends the type of an error, up to six places in our code, the app version and the system name. Never the error's message, which could hold a question or an answer. The server refuses anything of another shape (`content-studio/lib/app-errors.ts`), 30 reports an hour per network, and at most 500 different errors. The privacy policy says so, on the web and in the app. The Play data safety form must say so too ("Crash logs", not linked to the person).

## Practice copy

`cd admin && npm ci && npm run practice`, then open http://localhost:3100. Sign in with `owner@example.test`, password `practice`, code `123456`. It needs PostgreSQL's programs on the computer, uses a throwaway database with made-up students, and touches nothing real.

## Going live

Done on 26 December 2026, except steps 6 and 7, which only the owner can do. The same order serves for a later release; each step needs the founder's approval.

1. Back up the live database.
2. Apply the pending migrations, the last being `20261228000000_admin_site.sql`. Rehearse first: `content-studio/supabase/tests/upgrade/upgrade-rehearsal.sh`.
3. In Supabase, Authentication: check that TOTP (authenticator app) MFA is on.
4. Deploy the studio, so the app's server knows about hidden content and error reports.
5. Make a second Vercel project from this repository with root directory `admin`. Production variables: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `APP_SERVER_URL` (the studio's address). No secret key.
6. Sign in and set up the authenticator at once.
7. Check every line of the Health page.

The studio's Vercel project skips every Git build (Ignored Build Step), so a push does not deploy it. Deploy both sites with the Vercel CLI from a clean checkout.

Going back: delete the Vercel project. The studio keeps serving the app.
