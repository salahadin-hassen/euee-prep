/**
 * Papers and notes an administrator took off sale (content_hidden, migration
 * 20261228000000). Hidden content is left out of the lists and its download is
 * refused. Ids are pack ids, or "notes-<subject>".
 */

/** The hidden ids, or null when they could not be read. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export async function hiddenContent(supabase: any): Promise<ReadonlySet<string> | null> {
  const { data, error } = await supabase.from("content_hidden").select("content_id");
  // Nothing can be hidden before the migration is applied.
  if (error) return error.code === "PGRST205" || error.code === "42P01" ? new Set() : null;
  return new Set((data ?? []).map((r: { content_id: string }) => r.content_id));
}
