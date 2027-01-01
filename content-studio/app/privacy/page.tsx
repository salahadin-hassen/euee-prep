import type { Metadata } from "next";

export const metadata: Metadata = {
  title: { absolute: "EUEE Prep: Privacy Policy" },
  description: "What the EUEE Prep app does and does not do with your information.",
  robots: { index: true, follow: true },
};

/** Public page: Google Play needs a privacy policy link that opens without signing in. */
export default function PrivacyPolicy() {
  return (
    <main className="policy">
      <h1>EUEE Prep privacy policy</h1>
      <p className="soft">Last updated: 2 January 2027</p>

      <p>
        EUEE Prep is an Android app for practising past Ethiopian university entrance exams. Free papers need no
        account, and the app never asks for your location. Your name, a phone number and a password are asked for only if
        you choose to make an account, which you need to unlock every paper.
      </p>

      <h2>What stays on your phone</h2>
      <p>
        The stream you choose, the papers and notes you download, and your answers and scores are saved on your
        phone. The app does not send them to us. If backup is turned on in your Android settings, Google may include
        them in your own phone backup.
      </p>

      <h2>What happens when you go online</h2>
      <p>
        The app connects to the internet to show the list of papers and notes, to download them, to report an error,
        and, if you choose to, to sign in and to unlock every paper. Like every website, the companies that host them
        for us (Vercel and Supabase) receive your internet address (IP address) and the time of the request, and may
        keep this in technical logs to run and protect the service.
      </p>
      <p>
        With a download the app also sends a random ID made for this installation. To stop misuse we may keep which
        paper or notes were downloaded and when, with a scrambled form of that ID and of the internet address. We do
        not use any of this to identify you.
      </p>

      <h2>When something breaks</h2>
      <p>
        If the app runs into an error, it tells us the kind of error, where in the app&apos;s code it happened and the
        app version, so we can fix it. It sends no question, answer, name or phone model.
      </p>

      <h2>If you make an account</h2>
      <p>
        We keep your name, your phone number, a scrambled form of your password that we cannot read, a record of each order (its reference, status and amount) and whether your account has the unlock.
        You pay by Telebirr or CBE transfer to our account. When you report the transfer we keep the method, the
        transaction reference, the amount, the time and, if you give it, the sender&apos;s name, so a person can match it
        to our account statement. We use this only to give you access, restore it and answer questions about a payment.
        We send nothing to your phone number. We never ask for your Telebirr or bank PIN, password or codes, and we do
        not store card or mobile-money credentials.
      </p>
      <p>
        An unlocked account works on one phone. So when you are signed in, the app also sends the ID Android gives it
        on your phone, and we keep a scrambled form of it with your account. A new installation sends it once too, to
        find the account you already have on this phone and sign you in. If there is none, we do not keep it with any
        name or number. Signing out stops this until you sign in again.
      </p>

      <h2>What we do not do</h2>
      <p>The app has no advertising and no tracking or analytics tools. We do not sell or share personal information.</p>

      <h2>Deleting your information</h2>
      <p>
        Uninstall the app, or clear its storage in your Android settings. This removes your answers and downloaded
        papers from the phone. To delete an account, contact us; purchase records may have to be kept for as long as
        the law requires.
      </p>

      <h2>Students under 18</h2>
      <p>
        The app is made for secondary school students. Free papers need no personal information. An account holds
        only a name, a phone number, a password and purchase records.
      </p>

      <h2>Changes and contact</h2>
      <p>
        If this policy changes, the new version will be on this page with a new date. For questions, use the developer
        contact shown on the app&apos;s Google Play page.
      </p>
    </main>
  );
}
