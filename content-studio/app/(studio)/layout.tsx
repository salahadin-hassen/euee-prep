import { redirect } from "next/navigation";
import { Nav } from "@/components/nav";
import { requireAdmin } from "@/lib/auth/staff";
import { createClient } from "@/lib/supabase/server";

export default async function StudioLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");
  // Signing in is not enough. RLS guards every table as well; this keeps the
  // pages from rendering at all for students, reviewers and new sign-ups.
  const { error } = await requireAdmin(supabase, "open the Studio");
  return (
    <div className="frame">
      <Nav />
      <main>{error ? <section><h1>This account cannot open the Studio</h1><p>{error} Sign out and use the owner&apos;s account.</p></section> : children}</main>
    </div>
  );
}
