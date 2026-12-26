/**
 * The data of a query, or an error for the page's error screen. A failed read
 * must never look like an empty paper or finished work.
 */
export function must<T>(result: { data: T; error: { message: string } | null }): T {
  if (result.error) throw new Error(`Could not load this page: ${result.error.message}`);
  return result.data;
}
