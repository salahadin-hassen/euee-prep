import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { afterHref, inScope, nextQuestion, questionNumber, reviewTarget } from "../lib/review-queue.ts";

const list = (...statuses: string[]) => statuses.map((status, order_index) => ({ id: `q${order_index}`, order_index, status }));
const at = (after: number | null, ...statuses: string[]) => nextQuestion(list(...statuses), after)?.order_index ?? null;

describe("review order", () => {
  it("goes forward from where the reviewer was, then wraps round", () => {
    assert.equal(at(null, "unverified", "unverified"), 0);
    assert.equal(at(1, "unverified", "verified", "unverified"), 2);
    assert.equal(at(2, "unverified", "verified", "verified"), 0);
  });
  it("'Flag & skip' skips: flagged questions wait until the rest is done", () => {
    assert.equal(at(0, "flagged", "unverified", "unverified"), 1);
    assert.equal(at(2, "flagged", "verified", "unverified"), 2);
    assert.equal(at(2, "flagged", "verified", "verified", "flagged"), 3);
    assert.equal(at(3, "flagged", "verified", "verified", "flagged"), 0);
  });
  it("ends when everything is checked", () => assert.equal(at(1, "verified", "verified"), null));
  it("keeps to the reviewer's range", () => {
    const scope = { start_order_index: 2, end_order_index: 4 };
    assert.deepEqual([1, 2, 4, 5].map((order_index) => inScope({ order_index }, scope)), [false, true, true, false]);
    assert.ok(inScope({ order_index: 9 }, null));
  });
  it("reads question numbers strictly", () => {
    assert.equal(questionNumber("4"), 3);
    for (const bad of [undefined, "", "0", "-1", "1.5", "4x", "1e3"]) assert.equal(questionNumber(bad), null, String(bad));
  });
  it("a form with a bad id is refused, so it cannot redirect elsewhere", () => {
    const id = "11111111-2222-3333-4444-555555555555";
    const form = (over: Record<string, string> = {}) => {
      const data = new FormData();
      for (const [k, v] of Object.entries({ question_id: id, project_id: id, order_index: "3", assignment_id: "", ...over })) data.set(k, v);
      return reviewTarget(data);
    };
    assert.deepEqual(form(), { questionId: id, projectId: id, orderIndex: 3, assignmentId: "" });
    for (const [k, v] of [["project_id", "/evil.example"], ["question_id", ""], ["order_index", "x"], ["assignment_id", "1"]]) assert.equal(form({ [k]: v }), null, k);
    assert.equal(afterHref(id, 3, id), `/projects/${id}/review?after=4&assignment=${id}`);
  });
});
