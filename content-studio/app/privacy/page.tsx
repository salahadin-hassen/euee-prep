import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "EUEE Prep: Privacy Policy",
  description: "What the EUEE Prep app does and does not do with your information.",
  robots: { index: true, follow: true },
};

/** Public page: Google Play needs a privacy policy link that opens without signing in. */
export default function PrivacyPolicy() {
  return (
    <main className="content" style={{ maxWidth: 720, margin: "0 auto", lineHeight: 1.65 }}>
      <p className="eyebrow">EUEE Prep</p>
      <h1>Privacy Policy</h1>
      <p className="lede">Last updated: 20 December 2026</p>

      <p>
        EUEE Prep is an Android app for practising past Ethiopian university entrance exams. Free papers need no
        account, and the app does not ask for your name, phone number or location. An email address is asked for only
        if you choose to unlock every paper or restore an unlock on a new phone.
      </p>

      <h2 style={{ marginTop: 32 }}>What stays on your phone</h2>
      <p>
        The stream you choose, the papers you download, your answers and scores, and a random ID made for this
        installation are saved on your phone. The app does not send them to us. If backup is turned on in your
        Android settings, Google may include them in your own phone backup.
      </p>

      <h2 style={{ marginTop: 32 }}>What happens when you go online</h2>
      <p>
        The app connects to the internet only to show the list of papers and to download them. Like every website,
        the companies that host them for us (Vercel and Supabase) receive your internet address (IP address) and the
        time of the request. They may keep this in technical logs to run and protect the service. We do not use it to
        identify you.
      </p>

      <h2 style={{ marginTop: 32 }}>If you unlock every paper</h2>
      <p>
        Unlocking needs an account so the unlock can come back on a new phone. We keep your email address, a record
        of each purchase (its status, amount and the payment reference) and whether your account has the unlock. We
        use them only to give you access, restore it and answer questions about a payment. Sign-in codes are sent by
        email through Supabase. The payment itself is handled by a payment provider, which will be named here before
        payments open; we do not see or store card or mobile-money details.
      </p>

      <h2 style={{ marginTop: 32 }}>What we do not do</h2>
      <p>The app has no advertising and no tracking or analytics tools. We do not sell or share personal information.</p>

      <h2 style={{ marginTop: 32 }}>Deleting your information</h2>
      <p>
        Uninstall the app, or clear its storage in your Android settings. This removes your answers and downloaded
        papers from the phone. To delete an account, contact us; purchase records may have to be kept for as long as
        the law requires.
      </p>

      <h2 style={{ marginTop: 32 }}>Students under 18</h2>
      <p>
        The app is made for secondary school students. Free papers need no personal information. An account holds
        only an email address and purchase records.
      </p>

      <h2 style={{ marginTop: 32 }}>Changes and contact</h2>
      <p>
        If this policy changes, the new version will be on this page with a new date. For questions, use the developer
        contact shown on the app&apos;s Google Play page.
      </p>
    </main>
  );
}
