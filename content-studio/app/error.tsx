"use client";

export default function ErrorPage({ reset }: { error: Error & { digest?: string }; reset: () => void }) {
  return (
    <main className="door">
      <h1>This page could not be loaded</h1>
      <p>Nothing was changed. Check your connection and try again.</p>
      <button className="button fit" onClick={reset}>Try again</button>
    </main>
  );
}
