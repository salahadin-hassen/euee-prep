# The payment checker

Looks up a reported Telebirr or CBE transfer on the bank's own public receipt page, so the founder does not have to (Decision 055). It ships switched off.

**No real receipt has been read yet.** The parsers were written from the banks' page structure and tested with made-up receipts. Trial mode exists to find out what real ones look like before any money depends on it.

## How it works

1. A student reports a transfer. The database queues a check.
2. A small program (`content-studio/scripts/payment-checker.ts`) on a computer **in Ethiopia** asks the server for the next check. It gets a receipt number and nothing about the student.
3. It opens the receipt at the bank and sends the page back unread. Two fixed addresses, no redirects, certificates always checked.
4. The server reads the page strictly. A field that is missing, repeated or odd makes it unreadable.
5. `settle_payment_check` in the database decides, in one transaction.

It approves only when **every** rule passes: completed; in birr; exactly the price; to our account and our name; sent after the order was made; the receipt is the one the student named; the transfer never paid for anything before; its note has this order's number; and the daily limit is not reached. It never rejects. Anything else stays in Payments with the reason.

| Mode | What happens |
|---|---|
| Off | Nothing is looked up |
| Trial (`shadow`) | Receipts are looked up and the result is shown. Nothing is approved |
| On | A transfer that passes every rule is approved |

A bank that does not answer is asked again up to 10 times over four to five hours. Then the payment waits for the founder.

## What it cannot do

- Telebirr often drops connections, and answers few servers abroad. CBE's page is reported to serve only recent receipts. Both can change without notice; payments then simply wait for the founder.
- Someone who controls the checker's computer, or holds its secret, could send a made-up page. The daily limit caps the loss, and the daily comparison with the bank statement finds it. Compare even when it is on.
- CBE needs the receipt link, not only the `FT…` number.
- CBE's times are read as Ethiopian time. If that is wrong, payments wait for the founder; none is approved wrongly.

## Starting it

1. Apply the migrations and deploy the server with `PAYMENT_CHECKER_SECRET`: at least 32 random characters, different from every other secret.
2. In Settings on the admin site, write each account name exactly as a real receipt shows it. Choose **Trial**.
3. On the computer in Ethiopia, with Node 22.7 or newer:
   ```
   cd content-studio
   STUDIO_URL=https://… PAYMENT_CHECKER_SECRET=… node --experimental-strip-types scripts/payment-checker.ts
   ```
   It only makes outgoing connections. It must keep running; the Home page warns after 15 minutes of silence.
4. Send one small real payment by Telebirr and one by CBE, and compare what the Payments page shows with the statement.
5. Choose **On**, with a low daily limit, only after at least ten trial results in a row match your own decisions.

To stop it, choose Off. That works at once, even for a receipt already on its way.

Addresses and CBE's field names were learned from [cheki](https://github.com/1RB/cheki) (MIT). No code was copied.
