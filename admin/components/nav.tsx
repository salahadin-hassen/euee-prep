"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { signOut } from "@/app/actions";
import { Icon, type IconName } from "@/components/icons";

const PAGES = [["/", "Home"], ["/payments", "Payments"], ["/students", "Students"], ["/content", "Content"], ["/health", "Health"], ["/settings", "Settings"], ["/history", "History"]] as const;

export function Nav({ waiting }: { waiting: number }) {
  const path = usePathname();
  const here = (href: string) => (href === "/" ? path === "/" : path.startsWith(href)) ? "page" as const : undefined;
  const link = ([href, name]: readonly [string, string]) => (
    <Link key={href} href={href} aria-current={here(href)}>
      {name}{href === "/payments" && waiting > 0 && <span className="waiting" aria-label={`${waiting} waiting`}>{waiting}</span>}
    </Link>
  );
  const tab = ([href, name]: readonly [string, string]) => (
    <Link key={href} href={href} aria-current={here(href)}>
      <span className="pic"><Icon name={(href.slice(1) || "home") as IconName} />{href === "/payments" && waiting > 0 && <span className="waiting" aria-label={`${waiting} waiting`}>{waiting}</span>}</span>
      {name}
    </Link>
  );
  return (
    <>
      <nav className="side" aria-label="Pages">
        <div className="name">EUEE Prep admin</div>
        {PAGES.map(link)}
        <form action={signOut}><button>Sign out</button></form>
      </nav>
      <nav className="phone-bar" aria-label="Pages">
        {PAGES.slice(0, 4).map(tab)}
        {/* The path as key closes the sheet once a page opens. */}
        <details key={path}>
          <summary className={PAGES.slice(4).some(([h]) => here(h)) ? "here" : ""}><Icon name="more" />More</summary>
          <div className="sheet">
            {PAGES.slice(4).map(link)}
            <form action={signOut}><button>Sign out</button></form>
          </div>
        </details>
      </nav>
    </>
  );
}
