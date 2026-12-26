/**
 * The whole publish flow (lib/publish-pack.ts) against an in-memory stand-in
 * for Supabase: what gets stored, under which version, and what the student
 * catalog then serves. There is no staging Supabase project, so this is the
 * end-to-end check for versioning (docs/content-versioning.md).
 */
import assert from "node:assert/strict";
import { beforeEach, describe, it } from "node:test";
import type { SupabaseClient } from "@supabase/supabase-js";
import { CONTENT_PACK_FILENAME, type ExportProject, type ExportQuestion } from "../lib/export-pack.ts";
import { latestPerPack, readPackZip } from "../lib/pack-versioning.ts";
import { publishApprovedProject } from "../lib/publish-pack.ts";
import type { PublishedPaperRow } from "../lib/published-papers.ts";
import { sampleProject, sampleQuestions } from "./fixtures/export-sample.ts";

type Row = Record<string, unknown>;

class FakeSupabase {
  tables: Record<string, Row[]> = { projects: [], questions: [], published_papers: [] };
  objects = new Map<string, Uint8Array>();
  uploads: string[] = [];
  failInsert = false;
  /** Every table and storage call, reads included. */
  calls: string[] = [];
  /**
   * Answer to paper_distribution_eligibility. The default is what PostgREST
   * says while migration 20261224000000 is not applied: no such function.
   */
  eligibility: { data: unknown; error: { code?: string; message: string } | null } = {
    data: null,
    error: { code: "PGRST202", message: "Could not find the function public.paper_distribution_eligibility" },
  };

  async rpc(name: string) {
    this.calls.push(`rpc:${name}`);
    return this.eligibility;
  }

  from(table: string) {
    this.calls.push(`from:${table}`);
    const tables = this.tables;
    const filters: [string, unknown][] = [];
    let single = false;
    const run = () => {
      const rows = (tables[table] ?? []).filter((r) => filters.every(([k, v]) => r[k] === v));
      if (single) {
        return rows.length === 1
          ? { data: rows[0], error: null }
          : { data: null, error: { message: "not found" } };
      }
      return { data: rows, error: null };
    };
    const builder = {
      select: () => builder,
      eq: (col: string, val: unknown) => {
        filters.push([col, val]);
        return builder;
      },
      order: () => builder,
      single: () => {
        single = true;
        return builder;
      },
      insert: async (row: Row) => {
        if (this.failInsert) return { error: { message: "connection lost" } };
        const rows = tables[table];
        if (rows.some((r) => r.pack_id === row.pack_id && r.pack_version === row.pack_version)) {
          return { error: { message: "duplicate key value violates unique constraint" } };
        }
        rows.push(row);
        return { error: null };
      },
      then: (resolve: (v: unknown) => void) => resolve(run()),
    };
    return builder;
  }

  get storage() {
    const objects = this.objects;
    const uploads = this.uploads;
    const calls = this.calls;
    return {
      from: (bucket: string) => ({
        upload: async (path: string, bytes: Uint8Array) => {
          calls.push(`upload:${bucket}/${path}`);
          if (objects.has(`${bucket}/${path}`)) return { error: { message: "The resource already exists" } };
          uploads.push(`${bucket}/${path}`);
          objects.set(`${bucket}/${path}`, bytes);
          return { error: null };
        },
        download: async (path: string) => {
          calls.push(`download:${bucket}/${path}`);
          const bytes = objects.get(`${bucket}/${path}`);
          return bytes
            ? { data: new Blob([new Uint8Array(bytes)]), error: null }
            : { data: null, error: { message: "missing" } };
        },
      }),
    };
  }
}

const PRODUCTION = { VERCEL_ENV: "production" };
const clone = <T>(value: T): T => structuredClone(value);
let db: FakeSupabase;
const client = () => db as unknown as SupabaseClient;

function seed(project: ExportProject, questions: ExportQuestion[]) {
  db.tables.projects.push(clone(project) as unknown as Row);
  for (const q of questions) db.tables.questions.push({ ...clone(q), project_id: project.id });
}

async function servedPack(packId: string) {
  const rows = latestPerPack(db.tables.published_papers as unknown as PublishedPaperRow[]);
  const row = rows.find((r) => r.pack_id === packId)!;
  const bytes = db.objects.get(`published-papers/${row.storage_path}`)!;
  return { row, pack: await readPackZip(bytes, CONTENT_PACK_FILENAME) };
}

describe("publish flow", () => {
  beforeEach(() => {
    db = new FakeSupabase();
    seed(sampleProject, sampleQuestions);
  });

  it("first publish is 1.0.0 and the catalog serves it", async () => {
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.equal(result.error, null);
    assert.equal(result.packId, "biology-2018-natural_science");
    assert.equal(result.packVersion, "1.0.0");
    const { row, pack } = await servedPack("biology-2018-natural_science");
    assert.equal(row.pack_version, "1.0.0");
    assert.equal(pack.pack_version, "1.0.0");
  });

  it("publishing unchanged content writes nothing", async () => {
    await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    const before = db.uploads.length;
    const again = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.equal(again.error, null);
    assert.equal(again.unchanged, true);
    assert.equal(again.packVersion, "1.0.0");
    assert.equal(db.uploads.length, before);
    assert.equal(db.tables.published_papers.length, 1);
  });

  it("a correction becomes 1.0.1 beside 1.0.0, with the same question ids", async () => {
    await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    const first = await servedPack("biology-2018-natural_science");

    (db.tables.questions[0] as { explanation: string }).explanation = "Corrected explanation.";
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);

    assert.equal(result.packVersion, "1.0.1");
    assert.equal(db.tables.published_papers.length, 2, "old version is kept");
    assert.ok(db.objects.has("published-papers/biology-2018-natural_science/1.0.0.zip"));
    const { row, pack } = await servedPack("biology-2018-natural_science");
    assert.equal(row.pack_version, "1.0.1");
    const ids = (p: Record<string, unknown>) => (p.questions as { id: string }[]).map((q) => q.id);
    assert.deepEqual(ids(pack), ids(first.pack));
    assert.equal((pack.questions as { explanation: string }[])[0].explanation, "Corrected explanation.");
  });

  it("an unreadable newest ZIP is treated as changed, never overwritten", async () => {
    await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    db.objects.delete("published-papers/biology-2018-natural_science/1.0.0.zip");
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.equal(result.packVersion, "1.0.1");
  });

  it("a publish that failed half way is finished by the next one, without replacing its file", async () => {
    db.failInsert = true;
    assert.match((await publishApprovedProject(client(), sampleProject.id, PRODUCTION)).error ?? "", /Failed to register/);
    assert.equal(db.tables.published_papers.length, 0);
    const left = db.objects.get("published-papers/biology-2018-natural_science/1.0.0.zip");
    db.failInsert = false;
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.equal(result.error, null);
    assert.equal(result.packVersion, "1.0.1");
    assert.equal(db.objects.get("published-papers/biology-2018-natural_science/1.0.0.zip"), left, "a stored version is never replaced");
    const { row, pack } = await servedPack("biology-2018-natural_science");
    assert.equal(pack.pack_version, row.pack_version);
    assert.equal(row.size_bytes, db.objects.get(`published-papers/${row.storage_path}`)!.byteLength);
  });

  it("a second paper with the same identity is refused before anything is stored", async () => {
    seed({ ...sampleProject, id: "99999999-0000-0000-0000-000000000000", title: "Biology 2018 (copy)" }, []);
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.match(result.error ?? "", /same subject, year and stream/);
    assert.equal(db.uploads.length, 0);
  });

  it("a re-sit publishes under its own pack id once exam_round exists", async () => {
    seed(
      { ...sampleProject, id: "99999999-0000-0000-0000-000000000000", exam_round: 2 },
      sampleQuestions.map((q) => ({ ...q, id: q.id.replace("aaaaaaaa", "bbbbbbbb") })),
    );
    const main = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    const resit = await publishApprovedProject(client(), "99999999-0000-0000-0000-000000000000", PRODUCTION);
    assert.equal(main.packId, "biology-2018-natural_science");
    assert.equal(resit.packId, "biology-2018-natural_science-r2");
    assert.equal(resit.packVersion, "1.0.0");
  });

  it("a manual paper publishes when the gate says it is not gated", async () => {
    db.eligibility = { data: { source_imported: false, eligible: true }, error: null };
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.equal(result.error, null);
    assert.equal(result.packVersion, "1.0.0");
  });

  it("a source paper with unverified rights is refused before anything is stored", async () => {
    db.eligibility = {
      data: { source_imported: true, eligible: false, reason: "Rights basis is public_exam_unverified and no documented exception is recorded. Publishing is blocked." },
      error: null,
    };
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.match(result.error ?? "", /Publishing is blocked: Rights basis is public_exam_unverified/);
    assert.equal(db.uploads.length, 0);
    assert.equal(db.tables.published_papers.length, 0);
  });

  it("a source paper with pending source changes is refused", async () => {
    db.eligibility = { data: { source_imported: true, eligible: false, reason: "2 source change(s) are waiting for review." }, error: null };
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.match(result.error ?? "", /waiting for review/);
    assert.equal(db.uploads.length, 0);
  });

  it("the gate fails closed when it cannot be checked", async () => {
    db.eligibility = { data: null, error: { code: "08006", message: "connection failure" } };
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.match(result.error ?? "", /Could not check whether this paper may be distributed/);
    assert.equal(db.uploads.length, 0);
  });

  it("a source paper with a documented exception publishes", async () => {
    db.eligibility = { data: { source_imported: true, eligible: true, exception_id: "e1" }, error: null };
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.equal(result.error, null);
  });

  it("an unapproved paper is refused", async () => {
    (db.tables.projects[0] as { status: string }).status = "in_review";
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.match(result.error ?? "", /approved/);
    assert.equal(db.uploads.length, 0);
  });
});

describe("publishing from a non-production deployment", () => {
  const readOnlyEnvs: Record<string, Record<string, string>> = {
    "Vercel preview": { VERCEL_ENV: "preview" },
    "Vercel preview with every override set": {
      VERCEL_ENV: "preview",
      STUDIO_ALLOW_LOCAL_WRITES: "true",
      STUDIO_READ_ONLY: "false",
    },
    "Vercel development": { VERCEL_ENV: "development" },
    "Vercel with VERCEL_ENV missing": { VERCEL: "1" },
    "production with the emergency switch on": { VERCEL_ENV: "production", STUDIO_READ_ONLY: "true" },
    "a local run without opting in": {},
  };

  for (const [name, env] of Object.entries(readOnlyEnvs)) {
    it(`${name}: refuses, and reads or writes nothing`, async () => {
      db = new FakeSupabase();
      seed(sampleProject, sampleQuestions);
      // The live state: version 1.0.0 already published.
      await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
      const catalogBefore = structuredClone(db.tables.published_papers);
      const objectsBefore = new Map(db.objects);
      db.calls = [];
      (db.tables.questions[0] as { explanation: string }).explanation = "Edited on a preview.";

      const result = await publishApprovedProject(client(), sampleProject.id, env);

      assert.match(result.error ?? "", /read-only/);
      assert.equal(result.packVersion, null);
      assert.deepEqual(db.calls, [], "no Supabase call at all");
      assert.deepEqual(db.tables.published_papers, catalogBefore, "catalog unchanged");
      assert.deepEqual(db.objects, objectsBefore, "stored ZIPs unchanged");
    });
  }

  it("the same publish works on production", async () => {
    db = new FakeSupabase();
    seed(sampleProject, sampleQuestions);
    await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    (db.tables.questions[0] as { explanation: string }).explanation = "Corrected.";
    const result = await publishApprovedProject(client(), sampleProject.id, PRODUCTION);
    assert.equal(result.error, null);
    assert.equal(result.packVersion, "1.0.1");
  });
});
