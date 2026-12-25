import Link from "next/link";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { isAdminRole, isStaffRole } from "@/lib/auth/roles";
import { SignOutButton } from "@/components/sign-out-button";
import { NotificationBell } from "@/components/notification-bell";
import { listNotifications, getUnreadCount } from "./_actions/notification";

export default async function StudioLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();
  if (!user) redirect("/login");

  const { data: profile } = await supabase
    .from("profiles")
    .select("display_name, role")
    .eq("id", user.id)
    .single();

  // Signing in is not enough: only staff roles get the studio. A new sign-up
  // ("pending") or a student account (no profile) sees this and nothing else.
  // RLS still guards every table; this keeps the pages from rendering at all.
  if (!profile || !isStaffRole(profile.role)) {
    return (
      <main className="content" style={{ maxWidth: 560, margin: "15vh auto" }}>
        <h1>No studio access yet</h1>
        <p className="lede">
          You are signed in, but this account has not been given a studio role. Ask the studio owner to give you access,
          then sign in again.
        </p>
        <SignOutButton />
      </main>
    );
  }
  const admin = isAdminRole(profile.role);

  const displayName = profile.display_name || user.email || "You";

  const [notifications, unread] = await Promise.all([
    listNotifications(),
    getUnreadCount(),
  ]);

  return (
    <div className="shell">
      <aside className="sidebar">
        <Link className="brand" href="/projects">
          <span className="brand-mark">E</span>
          <span>Studio</span>
        </Link>
        <nav className="nav" aria-label="Navigation">
          <Link href="/projects">Papers</Link>
          {admin && <Link href="/admin/payments">Payments</Link>}
          {admin && <Link href="/admin/notes">Notes</Link>}
          {admin && <Link href="/admin/content-source">Content repository</Link>}
          {admin && <Link href="/admin/operations">Operations</Link>}
        </nav>
        <div className="sidebar-bottom">
          <SignOutButton />
        </div>
      </aside>
      <div className="main">
        <header className="topbar">
          <div />
          <NotificationBell initialNotifications={notifications} initialUnread={unread} />
          <div className="user-chip">
            <span>{displayName}</span>
            <span className="avatar">
              {displayName.slice(0, 1).toUpperCase()}
            </span>
          </div>
        </header>
        {children}
      </div>
    </div>
  );
}
