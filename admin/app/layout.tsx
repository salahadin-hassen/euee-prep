import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import "./globals.css";

const font = localFont({ src: "./hanken-grotesk.ttf", variable: "--font", weight: "100 900" });

export const metadata: Metadata = { title: { default: "EUEE Prep admin", template: "%s, EUEE Prep admin" }, robots: { index: false, follow: false } };
export const viewport: Viewport = { width: "device-width", initialScale: 1, themeColor: "#ffffff" };
// Every page is one person's private view, and carries its own script nonce.
export const dynamic = "force-dynamic";

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return <html lang="en" className={font.variable}><body>{children}</body></html>;
}
