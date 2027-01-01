# Physical-device test plan

Nothing in this plan has been run yet for the manual payment flow. On 22 December 2026, an earlier build (all papers sealed, no manual payments) was installed on a TECNO KJ7 with `adb install -r`. Existing progress was kept and papers opened. It could not be checked that the data on the phone is actually sealed: the release build allows no storage access. Record each result below as you go, with the date, phone and build.

## Setup

- **Phones:** at least two Android phones, including one low-end (2–3 GB RAM, Android 10–12) and the TECNO KJ7.
- **Server:** a throwaway Supabase project, never production, with:
  - all migrations applied;
  - a test price;
  - a test method with obviously fake details ("TEST ACCOUNT", "0000000000").
- **Studio:** a local studio pointed at that project (`npm run dev`), with an owner account and a second admin account.
- **Build:** a release APK built with `--dart-define=API_BASE_URL=<the throwaway studio URL>`.
- **Never** use real account details or move real money for these tests.

## Keystore and sealing

| # | Step | Expected | Result |
|---|---|---|---|
| 1 | Fresh install, download a free paper, open it | Opens; works in airplane mode | |
| 2 | Debug build only: `adb shell run-as com.sahelyon.eueeprep` and read the database with `sqlite3` | Question text and choices start with `enc1:`; no readable question text | |
| 3 | Upgrade over the previous build with progress | Progress kept; old papers open; step 2 shows them sealed after launch | |
| 4 | Clear app storage | App starts fresh; no crash | |
| 5 | Restore from a Google backup onto a second phone, if you can arrange it | App asks to sign in again; papers are re-downloaded, not shown broken | |
| 6 | Reboot, then open a paper offline | Opens | |
| 7 | Lock-screen security changed (PIN added or removed) | Papers still open, or the app asks to re-download; never crashes | |

## Sign-in

| # | Step | Expected | Result |
|---|---|---|---|
| 8 | First open of a new install | Name, +251 phone, password with an eye button, Sign Up, and Skip | |
| 9 | Skip | Stream choice, then the free papers work | |
| 10 | Sign up with a bad phone (`12345`), then a short password | Each problem is named; nothing is sent | |
| 11 | Sign up, sign out, sign in with a wrong and then the right password | Wrong: error; right: signed in | |
| 12 | Unlocked account: sign in on a second phone | Refused, "used on another phone"; the first phone keeps working | |
| 12a | Admin site: release the phone, sign in on the second, then open the first online | Second: every paper; first: signed out and paid papers locked | |
| 12b | Uninstall and reinstall the same build, open it with internet on | "Welcome back", no password asked, paid papers can be downloaded | |
| 12c | Sign out, then uninstall and reinstall | The sign-up screen; signing in works | |
| 12d | Sign out in airplane mode, open the app again online, then reinstall | The sign-up screen | |
| 12e | Admin site: make a new password, then use the signed-in app | Keeps working without asking for it | |

## Manual payment

| # | Step | Expected | Result |
|---|---|---|---|
| 13 | Before a price or method is set | No price, no buy button and no account details; "I already paid: check my access" is there | |
| 14 | After setting them, tap "Buy lifetime access" twice quickly | One order, with reference `EUEE-…` | |
| 15 | Copy buttons for the reference and number | Copied; snackbar shown | |
| 16 | Submit an empty form | Error shown; nothing sent | |
| 17 | Submit with a reference, amount and time | "We are checking your payment"; papers still locked | |
| 18 | Close and reopen the app | Still "checking" | |
| 19 | In the studio, reject with a reason; then "Check status" in the app | The reason is shown; "Buy lifetime access" is offered again | |
| 20 | New order, submit, approve in the studio as the second admin | After "Check status", every paper unlocks; paid paper downloads | |
| 21 | Airplane mode after approval | Downloaded paid papers open | |
| 22 | Revoke in the studio; open the app online | Paid papers lock after sync | |
| 23 | Second phone, same email | The unlock comes back after sign-in | |
| 24 | Second student submits the same transaction reference | Refused: "already been reported" | |

## Low-end and network

| # | Step | Expected | Result |
|---|---|---|---|
| 25 | Slow 3G or a weak signal: download, then submit a report | Clear error on failure; retry works; no duplicate order | |
| 26 | Low-end phone: open the unlock screen and the date picker | No jank that blocks use; keyboard does not hide the submit button | |
| 27 | Font size at maximum | Text wraps; nothing is cut off | |
