import Link from "next/link";

export const metadata = { title: "Page not found" };

export default function NotFound() {
  return (
    <main className="door">
      <h1>There is no page here</h1>
      <p>The address may be old: the Studio now has only the papers students get.</p>
      <Link className="button fit" href="/papers">Open the papers</Link>
    </main>
  );
}
