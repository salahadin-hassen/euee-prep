# Operations checklist

For the founder, and anyone else who runs EUEE Prep day to day. Each item takes minutes. Nothing here needs paid monitoring: the [admin site](admin-site.md), the Supabase dashboard and the Vercel dashboard are enough at this size.

## Every day (once payments are open)

1. **What needs you.** Open the admin site. Home lists it, most urgent first. For each payment under Payments, Waiting:
   - Open the Telebirr or CBE statement and find the transaction reference.
   - Check the amount equals the price, and the time is after the order was made.
   - Look for a red line: something does not match.
   - Found it: "Approve and unlock" with the amount that arrived, and tick the box.
   - Not found yet: leave it for up to one working day. Still not found: reject it, with a reason the student can act on, for example "We could not find a transfer with this reference. Check the reference on your receipt and send it again."
   - Never approve from a screenshot, a phone call or a message alone. Only the statement counts.
   - Nobody needs a student's PIN, password or code. If someone offers one, don't take it, and tell them to change it.
2. **Failed and stuck orders.**
   - Not paid yet: an order a student never paid stays here. It needs no action, and the student can cancel it.
   - Reported more than 24 hours ago: answer these first.
3. **Sign-in problems.** In Supabase, open Auth → Logs and look for email send failures. If codes are not arriving, check the SMTP provider's dashboard.

## Every week

1. **Reconcile.** On the admin site, under Payments, download the week's spreadsheet and compare it with the statements: same count, same total. Do this even when the automatic check is on. A transfer in the statement with no order belongs to a student who didn't report it; contact them by the phone number. An approval with no transfer means stop, then revoke it with a reason.
2. **Studio accounts.** In Supabase, open the `profiles` table. Check that every owner, admin, reviewer and uploader is someone you know, and that no one is waiting as `pending` without a reason.
3. **History.** On the admin site, look for changed prices, payment accounts and staff roles, and refunds. Each one should be a change you know about.
4. **Usage limits.** Check the Supabase and Vercel usage pages, to stay on the free plans or see a bill coming.

## Every month

1. **Backup check.**
   - Download one recent database backup (or `pg_dump` from the dashboard connection string) and one published pack.
   - Restore them on your own machine and open the pack in a debug build.
   - A backup you have never restored isn't verified. See `database-backup.md` and `source-material-backup.md`.
2. **Secrets.** Confirm that nothing in the repository holds a key: run the studio tests, which include `tracks no exam material`, and search for the service key's first characters.
3. **Dependencies.** Run `npm audit` in `content-studio` and `flutter pub outdated`. Update on a branch and run every suite.

## Publishing a paper

1. Review and approve it in the studio as usual.
2. Decide its tier: free trial or paid. Changing a tier is audited.
3. Publish. Then check the catalog lists it, and download it on a test phone, both signed out and signed in with a test account.

## Account recovery

- **A student reinstalled the app.** They sign in with the same number and password. Nothing for you to do.
- **A paid student has a new phone.** Ask for the transaction number of their payment and compare it with the one on that payment in the admin site (their student page links to it). Then use "Release the phone". A sign-in alone proves nothing: friends can share a password.
- **A student forgot their password.** Make the same check, then use "Make a new password" and send it to them. It is shown once. For a student who has not paid there is nothing to compare; a new password gives access to nothing.
- **"This number already has an account", but it is not theirs.** Find the number under Students. Without access: "Free the number". With access: the buyer typed a wrong number, so give that account the right one, which frees this one.
- **A staff member left.** Set their role to `pending`, or delete the user in Supabase Auth.
- **You (the owner) are locked out.** Reset your password from the Supabase dashboard. Keep the Supabase account itself protected with two-factor sign-in and a recovery code stored offline.

## Incidents

| What happened | First step | Then |
|---|---|---|
| Wrong approval (no money arrived) | Revoke it with a reason in Payments → Approved | Contact the student; check the week's other approvals by the same admin |
| Service key or database password leaked | Rotate the service key (Supabase → Settings → API) and redeploy Vercel with the new value | Check the audit log for role changes and entitlement grants since the leak |
| Studio account taken over | Set its role to `pending`; reset its password | Check the audit log for its actions |
| Papers leaked publicly | Note where they are and when | Encryption can't take back readable content. Consider a takedown request; check the download log for heavy users |
| Student sign-in stops | Check the Supabase Auth logs, and that its email provider is still on | Tell students on your channel; free papers keep working |
| A bad studio deploy | In Vercel, open Deployments, find the last good one, and choose "Promote to Production" | Fix on a branch |

## Rollback

- **Paid access.** Set `PAPER_ACCESS_MODE=open` on Vercel and redeploy. Every paper is open again at once, and no app update is needed.
- **Buying.** Turn off the payment methods in Payments → Price and accounts. Open orders stay, and you can still review them.
- **Studio.** Promote the previous deployment in Vercel.
- **Database.** Migrations are additive. Don't drop tables to roll back: switch the features off as above. Restore from a backup only for data loss, and only after copying the current state.
