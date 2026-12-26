import { STATUS, isWaiting, type OrderStatus } from "@/lib/payments";

const TONE: Partial<Record<OrderStatus, string>> = { approved: "good", rejected: "bad", revoked: "bad" };

export function StatusTag({ status }: { status: OrderStatus }) {
  return <span className={`tag ${isWaiting({ status }) ? "wait" : (TONE[status] ?? "")}`}>{STATUS[status]}</span>;
}
