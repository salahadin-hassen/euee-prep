"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { Icon } from "@/components/icons";
import { createClient } from "@/lib/supabase/client";

const ADMIN_SITE = "https://euee-prep-admin.vercel.app";

export function Nav() {
  const path = usePathname();
  const router = useRouter();
  const adding = path === "/papers/add";
  async function signOut() {
    await createClient().auth.signOut();
    router.push("/login");
    router.refresh();
  }
  const links = (
    <>
      <Link href="/papers" aria-current={adding ? undefined : "page"}>Papers</Link>
      <Link href="/papers/add" aria-current={adding ? "page" : undefined}>Add or correct</Link>
      <a href={ADMIN_SITE}>Admin site</a>
    </>
  );
  return (
    <>
      <nav className="side" aria-label="Pages">
        <div className="name">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img className="mark" src="/ibex.webp" alt="" width={32} height={32} />
          <span>EUEE Prep Studio</span>
        </div>
        {links}
        <button className="end" onClick={signOut}>Sign out</button>
      </nav>
      <nav className="phone-bar" aria-label="Pages">
        <Link href="/papers" aria-current={adding ? undefined : "page"}><Icon name="papers" />Papers</Link>
        <Link href="/papers/add" aria-current={adding ? "page" : undefined}><Icon name="add" />Add or correct</Link>
        <a href={ADMIN_SITE}><Icon name="admin" />Admin site</a>
        <button onClick={signOut}><Icon name="out" />Sign out</button>
      </nav>
    </>
  );
}
