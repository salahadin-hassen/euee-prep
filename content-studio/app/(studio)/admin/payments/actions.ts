"use server";

import { redirect } from "next/navigation";
import { assertStudioWritable } from "@/lib/deployment-mode";
import { createClient } from "@/lib/supabase/server";
import { parseMajorAmount, reviewMessage } from "@/lib/payment-review";

/*
 * Payment review. Every action runs with the administrator's own sign-in; the
 * database functions check the role again (require_payment_admin), so a
 * reviewer or student calling these gets nothing even if they reach them.
 */

function back(view: string, message: string, ok: boolean): never {
  redirect(`/admin/payments?view=${encodeURIComponent(view)}&${ok ? "ok" : "error"}=${encodeURIComponent(message)}`);
}

function field(formData: FormData, name: string): string {
  const v = formData.get(name);
  return typeof v === "string" ? v.trim() : "";
}

export async function startReview(formData: FormData) {
  assertStudioWritable();
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("start_payment_review", { p_order_id: field(formData, "order_id") });
  back("queue", error ? error.message : reviewMessage(String(data)), !error && data === "under_review");
}

export async function approvePayment(formData: FormData) {
  assertStudioWritable();
  const verified = parseMajorAmount(field(formData, "verified_amount"));
  if (verified === null) back("queue", "Enter the amount you saw arrive in the account.", false);
  if (field(formData, "confirm") !== "yes") back("queue", "Tick the box to confirm you found the transfer in the account records.", false);
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("approve_payment", {
    p_order_id: field(formData, "order_id"),
    p_verified_amount_minor: verified,
    p_note: field(formData, "note") || null,
  });
  back("queue", error ? error.message : reviewMessage(String(data)), !error && (data === "approved" || data === "already_approved"));
}

export async function rejectPayment(formData: FormData) {
  assertStudioWritable();
  const reason = field(formData, "reason");
  if (reason.length < 3) back("queue", "Give the student a reason for the rejection.", false);
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("reject_payment", {
    p_order_id: field(formData, "order_id"),
    p_reason: reason,
    p_note: field(formData, "note") || null,
  });
  back("queue", error ? error.message : reviewMessage(String(data)), !error && data === "rejected");
}

export async function revokePayment(formData: FormData) {
  assertStudioWritable();
  const reason = field(formData, "reason");
  if (reason.length < 3) back("approved", "Record why access is being revoked.", false);
  if (field(formData, "confirm") !== "yes") back("approved", "Tick the box to confirm the revocation.", false);
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("revoke_payment", { p_order_id: field(formData, "order_id"), p_reason: reason });
  back("approved", error ? error.message : reviewMessage(String(data)), !error && data === "revoked");
}

export async function savePrice(formData: FormData) {
  assertStudioWritable();
  const price = parseMajorAmount(field(formData, "price"));
  const currency = field(formData, "currency").toUpperCase();
  if (price === null || !/^[A-Z]{3}$/.test(currency)) back("settings", "Enter a price and a three-letter currency code.", false);
  const supabase = await createClient();
  const { data, error } = await supabase.from("products").update({ price_minor: price, currency })
    .eq("id", "all_papers_lifetime").select("id");
  back("settings", error ? error.message : data?.length ? "Price saved." : "Only administrators can change the price.", !error && Boolean(data?.length));
}

export async function saveChecker(formData: FormData) {
  assertStudioWritable();
  const mode = field(formData, "mode");
  const limit = Number(field(formData, "daily_limit"));
  if (!["off", "shadow", "on"].includes(mode)) back("settings", "Choose off, trial or on.", false);
  if (!Number.isInteger(limit) || limit < 1 || limit > 1000) back("settings", "Enter a daily limit from 1 to 1000.", false);
  const supabase = await createClient();
  const { data, error } = await supabase.from("payment_checker_settings")
    .update({ mode, daily_limit: limit, require_order_note: field(formData, "require_order_note") === "yes", updated_at: new Date().toISOString() })
    .eq("id", true).select("mode");
  back("settings", error ? error.message : data?.length ? "Automatic checking saved." : "Only administrators can change automatic checking.", !error && Boolean(data?.length));
}

export async function savePaymentMethod(formData: FormData) {
  assertStudioWritable();
  const id = field(formData, "method_id");
  const accountName = field(formData, "account_name") || null;
  const accountNumber = field(formData, "account_number") || null;
  const instructions = field(formData, "instructions") || null;
  const enabled = field(formData, "enabled") === "yes";
  if (enabled && (!accountName || !accountNumber)) back("settings", "Fill in the account name and number before turning a method on.", false);
  const supabase = await createClient();
  const { data, error } = await supabase.from("payment_methods")
    .update({ account_name: accountName, account_number: accountNumber, instructions, enabled, updated_at: new Date().toISOString() })
    .eq("id", id).select("id");
  back("settings", error ? error.message : data?.length ? "Payment method saved." : "Only administrators can change payment details.", !error && Boolean(data?.length));
}
