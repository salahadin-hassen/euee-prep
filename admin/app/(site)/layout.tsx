import { Nav } from "@/components/nav";
import { call } from "@/lib/supabase";

export default async function SiteLayout({ children }: { children: React.ReactNode }) {
  const { total } = await call<{ total: number }>("admin_payments", { p_view: "waiting" });
  return <div className="frame"><Nav waiting={total} /><main>{children}</main></div>;
}
