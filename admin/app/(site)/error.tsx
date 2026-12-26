"use client";

export default function PageError({ reset }: { reset: () => void }) {
  return (
    <>
      <h1>This page could not load</h1>
      <p>The database did not answer. Nothing was changed. If it keeps happening, look at status.supabase.com.</p>
      <button className="button" onClick={reset}>Try again</button>
    </>
  );
}
