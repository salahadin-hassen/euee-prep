import { paymentsCsv, type Order } from "@/lib/payments";
import { call } from "@/lib/supabase";

const DAY = /^\d{4}-\d{2}-\d{2}$/;

export async function GET(request: Request) {
  const params = new URL(request.url).searchParams;
  const [from, to] = [params.get("from") ?? "", params.get("to") ?? ""];
  const days = (Date.parse(to) - Date.parse(from)) / 86_400_000;
  if (!DAY.test(from) || !DAY.test(to) || !(days >= 0 && days <= 366)) return new Response("Choose two days, at most a year apart.", { status: 400 });
  const rows = await call<Order[]>("admin_payments_export", { p_from: from, p_to: to });
  return new Response(paymentsCsv(rows), {
    headers: { "Content-Type": "text/csv; charset=utf-8", "Content-Disposition": `attachment; filename="payments-${from}-to-${to}.csv"`, "Cache-Control": "no-store" },
  });
}
