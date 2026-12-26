import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import "./globals.css";

const font = localFont({ src: "./hanken-grotesk.ttf", variable: "--font", weight: "100 900" });

export const viewport: Viewport = { width: "device-width", initialScale: 1, viewportFit: "cover", themeColor: "#ffffff" };

export const metadata: Metadata = {
  title: { default: "EUEE Prep Studio", template: "%s, EUEE Prep Studio" },
  description: "Where EUEE Prep's papers are checked and published.",
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <html lang="en" className={font.variable}><body>{children}</body></html>;
}
