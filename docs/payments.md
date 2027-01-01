# Payments: manual Telebirr and CBE transfer

Decision 047, which replaces the payment part of Decision 046. There is no payment gateway and no webhook. A student sends money to the founder's Telebirr or CBE account and reports the transfer. An administrator checks it against the real account statement, then approves or rejects it on the [admin site](admin-site.md). The [payment checker](payment-checker.md) can do the first look, and approve when it is switched on (Decision 055).

Nothing is live. The migrations are not applied, buying stays closed until the founder sets a price and an account, and no real transaction has been made.

## Rules

1. **A report is not a payment.** Submitting a transfer moves the order to `submitted`. It grants nothing.
2. **An administrator approves,** with their own two-step sign-in, or the payment checker does when it is on and every rule passes. The database checks (`require_payment_admin`, `settle_payment_check`), so the site is not the guard. An administrator cannot approve their own order.
3. **The server owns every commercial detail:** product, price, currency, account name and number, available methods and order status. The app sends an idempotency key to create an order, and the transfer details to report one. The server ignores any amount, product or status the app sends.
4. **Nothing secret is collected.** There are no fields for a PIN, password, OTP or card. The app tells the student that nobody will ask for them.
5. **Every decision is recorded:** who decided, when, the amount they saw arrive, and the reason for a rejection or revocation. Every status change, and every change to the price or accounts, is written to `content_audit_log`.
6. **Buying is cleanly off until configured.** With no price, or no complete enabled method, the product reads `available: false`, shows no account details, and `create_purchase_order` returns `not_for_sale` or `no_payment_method`.

## Order states

```
awaiting_payment ──student reports──▶ submitted ──admin opens──▶ under_review
      │                                   │                          │
      └─student cancels─▶ cancelled       ├──────── approve ─────────┤──▶ approved ──revoke──▶ revoked
                                          └──────── reject ──────────┘──▶ rejected
```

- `approved` grants `all_papers_lifetime` (with `granted_by`). Approving again returns `already_approved` and changes nothing.
- `approved` needs the verified amount to equal the order's amount (`amount_mismatch` otherwise). A partial payment is rejected with a reason, never approved.
- `rejected` needs a reason, which the student sees. The student can then start a new order.
- `revoked` (refund, chargeback or fraud) needs a reason and a confirmation. It revokes the entitlement unless the student has another approved order.
- One open order per student (`purchase_orders_one_open`). The same transaction reference cannot be used twice for one method across open or approved orders (`purchase_orders_txn_once`).

## Student flow (app)

1. **Unlock screen.** It explains the one-time lifetime unlock and shows the server's price.
2. **Sign-in.** The student signs up with a name, phone number and password, or signs in with the last two. Nothing is sent to the number, so nobody has proved it is theirs.
3. **Buy lifetime access.** The server creates the order and returns:
   - the order reference, `EUEE-XXXXXXXX`;
   - the amount and currency;
   - the enabled methods, with account name and number.
4. **Send the money.** The student sends exactly that amount and writes the reference in the transfer's reason or note.
5. **Report the transfer.** The form asks for:
   - the method;
   - the transaction reference;
   - the amount sent;
   - the date and time;
   - the sender's name (optional).

   No receipt upload: see "Not built" below.
6. **"We are checking your payment."** The student can close the app. "Check status" asks the server again.
7. **The outcome.**
   - Approved: the app syncs entitlements, and papers unlock from the entitlement list only.
   - Rejected: the student sees the reason and can start a new order.

## Administrator flow (admin site, Payments)

Owners and admins only, after both sign-in steps. The database checks again on every click.

- **Waiting** lists reported payments, oldest first, each with what the automatic check found.
- **One payment** shows what it should be, what the student says and what the bank says, and marks the line that does not match. It names any other order that quotes the same transfer.
- **Approve and unlock** needs the amount that arrived and a tick for "I found this transfer in the account".
- **Reject** needs a reason, which the student reads.
- **Record a refund** needs a reason and a tick. It removes access. Send the money back first.
- **Search** covers every payment ever made. **Save for your books** downloads sales and refunds as a spreadsheet.
- **Settings** holds the price and the accounts. A method cannot be switched on without a name and a number of the right form.

## Reconciling (daily)

See `docs/operations-checklist.md`. In short:
1. Open the Telebirr and CBE statements for the period.
2. For each order under Waiting, find the transfer by transaction reference, then confirm amount, time and order reference.
3. Approve only what you found. Reject what you can't find after a reasonable wait, with a reason that tells the student what to check.
4. Once a week, compare the "Approved" list with the statements.

## Tables and functions

All are in migration `20261223000000_lifetime_unlock.sql` (not applied):

- `products`: price and currency, set in the studio.
- `payment_methods`: `telebirr` and `cbe`, seeded disabled with no details.
- `purchase_orders`: orders and their review fields.
- `student_accounts`: the phone number.
- `user_entitlements`: who has access.

Functions:

| Function | Who may call it | Purpose |
|---|---|---|
| `create_purchase_order` | server, service role | Create an order, or return the open one. |
| `submit_payment` | server, service role | Record the student's transfer report. |
| `cancel_purchase_order` | server, service role | Cancel an unpaid order. |
| `start_payment_review` | administrator sign-in | Mark an order under review. |
| `approve_payment` | administrator sign-in | Approve and grant the unlock. A CBE receipt link also needs the bank's FT number (`bank_number_needed`). |
| `reject_payment` | administrator sign-in | Reject, with a reason. |
| `revoke_payment` | administrator sign-in | Revoke after a refund, chargeback or fraud. |
| `payment_review_list` | administrator sign-in | The review queue. |

The student functions are executable only by `service_role`, which the server holds. The admin functions are executable by `authenticated`, and each checks the role and the second sign-in step. The service role cannot call them. It can call the payment checker's functions, so a leaked service key can lead to an approval while the checker is **on**, up to its daily limit; it cannot switch the checker on.

Tests: `supabase/tests/access.sql` (run with `npm run test:db`), `tests/lifetime-unlock.test.ts`, and the app's `test/features/account/`.

## Not built, on purpose

- **Receipt upload.** A screenshot carries more personal data (balance, other transactions, phone number) than the reference and amount, and reconciliation works from the statement anyway. If disputes show it is needed, add it as a private bucket with short retention and admin-only read.
- **A merchant API.** Telebirr and CBE offer none we have access to. The payment checker reads their public receipts instead.
- **Partial payments and top-ups.** Reject with a reason. The student starts a new order for the full amount, and the founder refunds the partial transfer outside the app.

## Founder decisions still open

- Price and currency.
- The Telebirr and CBE account names and numbers.
- Refund policy, and how long payment records are kept.
- Who besides the owner may approve.
