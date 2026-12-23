import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { attentionItems, type OperationsStatus } from "../lib/operations.ts";

const quiet: OperationsStatus = {
  generated_at: "2026-12-22T00:00:00Z",
  payments: { waiting: 0, waiting_over_24h: 0, oldest_waiting_hours: null, approved_7d: 3, rejected_7d: 0, revoked_7d: 0 },
  content: { pending_source_changes: 0, oldest_pending_change_days: null, import_runs_7d: {}, published_papers: 52, trial_papers: 12, last_published_at: null },
  extraction: { stuck: 0, failed_7d: 0 },
  downloads_24h: { allowed: 900, refused: 4, refused_by_reason: { rate_limited: 4 } },
  security_7d: { role_changes: 0, price_changes: 0, payment_account_changes: 0, revocations: 0 },
  accounts: { pending_staff_accounts: 0 },
};
const withChanges = (patch: (s: OperationsStatus) => void) => { const s = structuredClone(quiet); patch(s); return s; };

describe("operations attention list", () => {
  it("a quiet day needs nothing", () => assert.deepEqual(attentionItems(quiet), []));

  it("payments waiting over a day come first", () => {
    const items = attentionItems(withChanges((s) => { s.payments.waiting = 3; s.payments.waiting_over_24h = 2; s.accounts.pending_staff_accounts = 1; }));
    assert.equal(items[0].urgency, "now");
    assert.match(items[0].title, /^2 payments waiting more than a day$/);
    assert.equal(items[0].href, "/admin/payments");
    assert.equal(items.at(-1)!.urgency, "check");
  });

  it("recent payments are for today, not urgent", () => {
    const [item] = attentionItems(withChanges((s) => { s.payments.waiting = 1; }));
    assert.equal(item.urgency, "today");
    assert.equal(item.title, "1 payment to check");
  });

  it("a shrinking catalog is urgent", () => {
    const [item] = attentionItems(withChanges((s) => { s.content.published_papers = 40; }));
    assert.equal(item.urgency, "now");
  });

  it("stuck jobs, refused-download spikes and security changes are reported", () => {
    const titles = attentionItems(withChanges((s) => {
      s.extraction.stuck = 1; s.downloads_24h.refused = 500; s.security_7d.price_changes = 1; s.security_7d.role_changes = 1;
    })).map((i) => i.title);
    assert.ok(titles.includes("1 extraction job whose worker stopped"));
    assert.ok(titles.includes("500 downloads refused in a day"));
    assert.ok(titles.includes("2 role, price or payment-account changes this week"));
  });

  it("pending repository changes point at the content page", () => {
    const [item] = attentionItems(withChanges((s) => { s.content.pending_source_changes = 4; }));
    assert.equal(item.href, "/admin/content-source");
  });

  it("tiered mode with no free paper is urgent; open mode does not care", () => {
    const none = withChanges((s) => { s.content.trial_papers = 0; });
    assert.deepEqual(attentionItems(none, "open"), []);
    const [item] = attentionItems(none, "tiered");
    assert.equal(item.urgency, "now");
    assert.match(item.title, /no paper is marked free/);
    assert.deepEqual(attentionItems(quiet, "tiered"), []);
  });
});
