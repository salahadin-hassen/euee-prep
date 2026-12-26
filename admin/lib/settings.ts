/** admin_settings() */
export interface Settings {
  product: { price_minor: number | null; currency: string | null };
  methods: { id: string; display_name: string; account_name: string | null; account_number: string | null; instructions: string | null; enabled: boolean }[];
  checker: { mode: "off" | "shadow" | "on"; daily_limit: number; require_order_note: boolean; last_seen_at: string | null };
  admins: { email: string; role: string; last_sign_in_at: string | null }[];
}
