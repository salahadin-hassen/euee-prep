/**
 * From dropped files to students' phones (lib/paper-files.ts,
 * lib/paper-changes.ts, lib/publish-pack.ts) against an in-memory stand-in for
 * Supabase: what is refused, what is stored and under which version, and what
 * the student catalog then serves (docs/content-versioning.md).
 */
import assert from "node:assert/strict";
import { beforeEach, describe, it } from "node:test";
import type { SupabaseClient } from "@supabase/supabase-js";
import { CONTENT_PACK_FILENAME } from "../lib/export-pack.ts";
import { latestPerPack, readPackZip } from "../lib/pack-versioning.ts";
import { comparePapers, packQuestions } from "../lib/paper-changes.ts";
import { identityFromName, PaperFileError, readPaperFiles, type PaperFile } from "../lib/paper-files.ts";
import { checkPaper, publishPaper } from "../lib/publish-pack.ts";
import type { PublishedPaperRow } from "../lib/published-papers.ts";
import { arrangeShelf, roundOf } from "../lib/shelf.ts";
import { wordDiff } from "../lib/word-diff.ts";
import { png, question } from "./fixtures/content-repo.ts";

type Row = Record<string, unknown>;

class FakeSupabase {
  rows: Row[] = [];
  objects = new Map<string, Uint8Array>();
  failInsert = false;
  /** Runs once, just before the next upload: someone else acting meanwhile. */
  beforeUpload: (() => void) | null = null;
  calls: string[] = [];

  from(table: string) {
    this.calls.push(`from:${table}`);
    assert.equal(table, "published_papers");
    return {
      select: () => ({ eq: async (k: string, v: unknown) => ({ data: this.rows.filter((r) => r[k] === v), error: null }) }),
      insert: async (row: Row) => {
        if (this.failInsert) return { error: { message: "connection lost" } };
        this.rows.push(row);
        return { error: null };
      },
    };
  }
  get storage() {
    return {
      from: (bucket: string) => ({
        upload: async (path: string, bytes: Uint8Array, options: { upsert: boolean }) => {
          assert.equal(options.upsert, false, "a stored version is never replaced");
          const act = this.beforeUpload;
          this.beforeUpload = null;
          act?.();
          this.calls.push(`upload:${bucket}/${path}`);
          if (this.objects.has(path)) return { error: { message: "The resource already exists" } };
          this.objects.set(path, bytes);
          return { error: null };
        },
        download: async (path: string) => {
          this.calls.push(`download:${bucket}/${path}`);
          const bytes = this.objects.get(path);
          return bytes ? { data: new Blob([new Uint8Array(bytes)]), error: null } : { data: null, error: { message: "missing" } };
        },
      }),
    };
  }
}

const PRODUCTION = { VERCEL_ENV: "production" };
const PACK = "physics-2016-natural_science";
let db: FakeSupabase;
const client = () => db as unknown as SupabaseClient;
const json = (name: string, questions: unknown[], extra: object = {}): PaperFile => ({ name, bytes: new TextEncoder().encode(JSON.stringify({ questions, ...extra })) });
const paper = (...questions: unknown[]) => [json("physics-2016.json", questions), { name: "q02.png", bytes: png(2) }];
const three = () => [question(1), question(2), question(3)];

async function publish(files: PaperFile[]) {
  const check = await checkPaper(client(), files);
  return publishPaper(client(), files, { fingerprint: check.fingerprint!, live: check.live }, PRODUCTION);
}
async function served(packId = PACK) {
  const row = latestPerPack(db.rows as unknown as PublishedPaperRow[]).find((r) => r.pack_id === packId)!;
  return { row, pack: await readPackZip(db.objects.get(row.storage_path)!, CONTENT_PACK_FILENAME) };
}
const saying = (re: RegExp) => (e: unknown) => e instanceof PaperFileError && re.test(e.message);

beforeEach(() => { db = new FakeSupabase(); });

describe("which paper a file is", () => {
  it("is read from its name", () => {
    const of = (n: string) => identityFromName(n).packId;
    assert.equal(of("physics-2016.json"), PACK);
    assert.equal(of("maths-social-2015.json"), "mathematics-2015-social_science");
    assert.equal(of("sat-natural-2018.json"), "sat-2018-natural_science");
    assert.equal(of("economics-2017.json"), "economics-2017-social_science");
    assert.equal(of("english-natural-round3-2018.json"), "english-2018-natural_science-r3");
    assert.equal(of("english-social-round2-2018.json"), "english-2018-social_science-r2");
  });
  it("is refused when the name leaves it open", () => {
    for (const name of ["paper.json", "english-2016.json", "physics-social-2016.json", "astronomy-2016.json", "physics-16.json", "physics-2016 (1).json", "../physics-2016.json", "physics-round1-2016.json"]) {
      assert.throws(() => identityFromName(name), saying(/does not say which paper/), name);
    }
    assert.throws(() => identityFromName("physics-1016.json"), saying(/not an exam year/));
  });
});

describe("reading the files", () => {
  it("refuses what is not one paper", () => {
    assert.throws(() => readPaperFiles([{ name: "q02.png", bytes: png(2) }]), saying(/\.json file/));
    assert.throws(() => readPaperFiles([...paper(...three()), json("biology-2016.json", three())]), saying(/one paper at a time/));
    assert.throws(() => readPaperFiles([{ name: "physics-2016.json", bytes: new TextEncoder().encode("{") }]), saying(/could not be read/));
    assert.throws(() => readPaperFiles([json("physics-2016.json", [])]), saying(/no questions/));
  });
  it("names the question as students see it, and the booklet number when it differs", () => {
    const { problems } = readPaperFiles([json("physics-2016.json", [question(1), question(5, { correct_choice_index: null })])]);
    assert.deepEqual(problems.map((p) => [p.question, p.booklet]), [[2, 5]]);
    assert.match(problems[0].text, /No answer/);
  });
  it("reports pictures that belong to nothing", () => {
    const { problems } = readPaperFiles([...paper(...three()), { name: "q09.png", bytes: png(9) }, { name: "diagram.png", bytes: png(1) }]);
    assert.equal(problems.length, 2);
    assert.match(problems.map((p) => p.text).join(), /q09\.png has no question 9.*|diagram\.png is not part/);
  });
  it("reports a picture that is not a picture, and unknown content", () => {
    const files = [json("physics-2016.json", three(), { notes: "x" }), { name: "q02.png", bytes: new TextEncoder().encode("%" + "PDF-1.4") }];
    assert.match(readPaperFiles(files).problems.map((p) => p.text).join(), /something besides questions[^]*not a PNG/);
  });
});

describe("what a correction changes", () => {
  const packOf = async (...qs: unknown[]) => { db = new FakeSupabase(); await publish(paper(...qs)); return packQuestions((await served()).pack); };
  it("lists each changed part and leaves the rest alone", async () => {
    const live = await packOf(...three());
    const next = await packOf(question(1), question(2, { explanation: "Better." }), question(3, { correct_choice_index: 0 }));
    const c = comparePapers(live, next);
    assert.deepEqual(c.changed.map((q) => [q.number, q.parts]), [[2, ["explanation"]], [3, ["answer"]]]);
    assert.equal(c.same, 1);
    assert.equal(c.refusal, null);
  });
  it("lets questions be added at the end", async () => {
    const c = comparePapers(await packOf(...three()), await packOf(...three(), question(4)));
    assert.deepEqual(c.changed.map((q) => [q.number, q.before]), [[4, null]]);
    assert.equal(c.refusal, null);
  });
  it("refuses taking a question out, moving one, or putting one in the middle", async () => {
    const live = await packOf(...three());
    assert.match(comparePapers(live, live.slice(0, 2)).refusal ?? "", /Students have 3 questions and this file has 2/);
    assert.match(comparePapers(live, [live[1], live[0], live[2]]).refusal ?? "", /Question 1 is now question 2/);
    const extra = { ...live[2], prompt: "New in the middle?" };
    assert.match(comparePapers(live, [live[0], extra, live[1], live[2]]).refusal ?? "", /Question 2 is now question 3/);
  });
  it("is not confused by two questions that are the same", async () => {
    const live = await packOf(question(1), question(2, { prompt: "Twin?", choices: ["a", "b", "c", "d"] }), question(3, { prompt: "Twin?", choices: ["a", "b", "c", "d"] }));
    const twin = { ...live[2], prompt: "Fixed?" };
    assert.equal(comparePapers([live[0], live[2], live[2]], [live[0], live[2], twin]).refusal, null);
  });
});

describe("publishing", () => {
  it("a new paper is 1.0.0, and the catalog serves it", async () => {
    const check = await checkPaper(client(), paper(...three()));
    assert.deepEqual([check.live, check.next, check.count, check.questions.length], [null, "1.0.0", 3, 3]);
    assert.equal(db.rows.length + db.objects.size, 0, "checking writes nothing");
    assert.deepEqual(await publish(paper(...three())), { packId: PACK, version: "1.0.0" });
    const { row, pack } = await served();
    assert.equal(row.title, "EUEE Physics 2016");
    assert.equal(row.question_count, 3);
    assert.equal(row.size_bytes, db.objects.get(row.storage_path)!.byteLength);
    assert.match(packQuestions(pack)[1].image ?? "", /^data:image\/png;base64,/);
  });

  it("a correction is 1.0.1 beside 1.0.0, with the same question ids and title", async () => {
    await publish(paper(...three()));
    db.rows[0].title = "A title given earlier";
    const first = await served();
    const { version } = await publish(paper(question(1, { explanation: "Corrected." }), question(2), question(3)));
    assert.equal(version, "1.0.1");
    assert.deepEqual([...db.objects.keys()], [`${PACK}/1.0.0.zip`, `${PACK}/1.0.1.zip`], "the old version is kept");
    const { row, pack } = await served();
    assert.equal(row.title, "A title given earlier");
    assert.deepEqual(packQuestions(pack).map((q) => q.id), packQuestions(first.pack).map((q) => q.id));
    assert.equal(packQuestions(pack)[0].explanation, "Corrected.");
  });

  it("the same paper again is nothing to publish", async () => {
    await publish(paper(...three()));
    const check = await checkPaper(client(), paper(...three()));
    assert.equal(check.next, null);
    await assert.rejects(publish(paper(...three())), saying(/Nothing to publish/));
    assert.equal(db.objects.size, 1);
  });

  it("a paper with a problem, or that moves questions, stores nothing", async () => {
    await assert.rejects(publishPaper(client(), paper(question(1, { explanation: "" })), { fingerprint: "", live: null }, PRODUCTION), saying(/problems to fix/));
    await publish(paper(...three()));
    const files = [json("physics-2016.json", [question(2), question(1), question(3)])];
    const check = await checkPaper(client(), files);
    assert.equal(check.next, null);
    await assert.rejects(publishPaper(client(), files, { fingerprint: check.fingerprint!, live: "1.0.0" }, PRODUCTION), saying(/problems to fix/));
    assert.equal(db.objects.size, 1);
  });

  it("publishes only what was checked, over only the version it was compared with", async () => {
    const files = paper(...three());
    const check = await checkPaper(client(), files);
    const other = paper(question(1, { explanation: "Swapped." }), question(2), question(3));
    await assert.rejects(publishPaper(client(), other, { fingerprint: check.fingerprint!, live: null }, PRODUCTION), saying(/not the ones you checked/));
    await publish(other);
    await assert.rejects(publishPaper(client(), files, { fingerprint: check.fingerprint!, live: null }, PRODUCTION), saying(/published again since/));
    assert.equal(db.rows.length, 1);
  });

  it("a publish by someone else at the same moment wins, and is not undone", async () => {
    await publish(paper(...three()));
    const theirs = new FakeSupabase();
    theirs.rows = structuredClone(db.rows);
    theirs.objects = new Map(db.objects);
    await publishPaper(theirs as unknown as SupabaseClient, paper(question(1, { explanation: "Theirs." }), question(2), question(3)), await (async () => {
      const c = await checkPaper(client(), paper(question(1, { explanation: "Theirs." }), question(2), question(3)));
      return { fingerprint: c.fingerprint!, live: c.live };
    })(), PRODUCTION);
    db.beforeUpload = () => { db.rows = theirs.rows; db.objects = theirs.objects; };
    await assert.rejects(publish(paper(question(1, { explanation: "Mine." }), question(2), question(3))), saying(/published again since/));
    assert.equal(packQuestions((await served()).pack)[0].explanation, "Theirs.");
    assert.equal(db.rows.length, 2);
  });

  it("a publish that failed half way is finished by the next, without replacing its file", async () => {
    db.failInsert = true;
    await assert.rejects(publish(paper(...three())), saying(/could not be listed/));
    const left = db.objects.get(`${PACK}/1.0.0.zip`);
    db.failInsert = false;
    assert.equal((await publish(paper(...three()))).version, "1.0.1");
    assert.equal(db.objects.get(`${PACK}/1.0.0.zip`), left);
    const { row, pack } = await served();
    assert.equal(pack.pack_version, row.pack_version);
  });

  it("when the version students have cannot be opened, nothing goes over it", async () => {
    await publish(paper(...three()));
    db.objects.clear();
    await assert.rejects(checkPaper(client(), paper(...three())), saying(/could not be opened/));
  });

  it("a re-sit is a paper of its own", async () => {
    await publish([json("english-natural-2018.json", [question(1)])]);
    assert.deepEqual(await publish([json("english-natural-round3-2018.json", [question(1)])]), { packId: "english-2018-natural_science-r3", version: "1.0.0" });
    assert.equal((await served("english-2018-natural_science-r3")).row.title, "EUEE English 2018 (round 3)");
    assert.equal(roundOf("english-2018-natural_science-r3"), 3);
  });
});

describe("publishing from a non-production deployment", () => {
  const readOnlyEnvs: Record<string, Record<string, string>> = {
    "Vercel preview": { VERCEL_ENV: "preview" },
    "Vercel preview with every override set": { VERCEL_ENV: "preview", STUDIO_ALLOW_LOCAL_WRITES: "true", STUDIO_READ_ONLY: "false" },
    "Vercel development": { VERCEL_ENV: "development" },
    "Vercel with VERCEL_ENV missing": { VERCEL: "1" },
    "production with the emergency switch on": { VERCEL_ENV: "production", STUDIO_READ_ONLY: "true" },
    "a local run without opting in": {},
  };
  for (const [name, env] of Object.entries(readOnlyEnvs)) {
    it(`${name}: refuses, and reads or writes nothing`, async () => {
      await publish(paper(...three()));
      const next = paper(question(1, { explanation: "Edited on a preview." }), question(2), question(3));
      const check = await checkPaper(client(), next);
      const before = [structuredClone(db.rows), new Map(db.objects)];
      db.calls = [];
      await assert.rejects(publishPaper(client(), next, { fingerprint: check.fingerprint!, live: check.live }, env), saying(/read-only/));
      assert.deepEqual(db.calls, [], "no Supabase call at all");
      assert.deepEqual([db.rows, db.objects], before);
    });
  }
});

describe("the shelf", () => {
  const p = (pack_id: string, over: object = {}) => ({ pack_id, pack_version: "1.0.0", subject_title: "English", subject_slug: "english", stream: "natural_science", year: 2018, question_count: 10, ...over });
  it("counts each paper once, newest year first, and leaves gaps where there is no paper", () => {
    const s = arrangeShelf([p("english-2018-natural_science"), p("english-2018-natural_science", { pack_version: "1.0.1", question_count: 12 }), p("english-2018-natural_science-r3"), p("english-2016-social_science", { stream: "social_science", year: 2016 })]);
    assert.deepEqual([s.papers, s.questions, s.years], [3, 32, [2018, 2016]]);
    const english = s.streams[0].rows.find((r) => r.subject === "English")!;
    assert.deepEqual(english.years.get(2018)!.map((x) => x.pack_id), ["english-2018-natural_science", "english-2018-natural_science-r3"]);
    assert.deepEqual(english.years.get(2016), []);
  });
  it("shows a paper whose subject it does not know", () => {
    const s = arrangeShelf([p("civics-2018-social_science", { subject_title: "Civics", stream: "social_science" })]);
    assert.ok(s.streams[1].rows.some((r) => r.subject === "Civics"));
  });
});

describe("word differences", () => {
  it("marks only the words that changed, and loses nothing", () => {
    const d = wordDiff("the cat sat down", "the dog sat down");
    assert.deepEqual(d, [{ text: "the ", kind: "same" }, { text: "cat", kind: "out" }, { text: "dog", kind: "in" }, { text: " sat down", kind: "same" }]);
    for (const [a, b] of [["", "new"], ["old", ""], ["a b\nc", "a c\nb c"], ["same", "same"]]) {
      const parts = wordDiff(a, b);
      assert.equal(parts.filter((x) => x.kind !== "in").map((x) => x.text).join(""), a);
      assert.equal(parts.filter((x) => x.kind !== "out").map((x) => x.text).join(""), b);
    }
  });
});
