import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { Questions } from "@/components/questions";
import { comparePackVersions } from "@/lib/pack-versioning";
import { packQuestions } from "@/lib/paper-changes";
import { readLivePaper } from "@/lib/publish-pack";
import { roundOf, STREAM_NAMES } from "@/lib/shelf";
import { createClient } from "@/lib/supabase/server";

const PACK_ID = /^[a-z0-9][a-z0-9_-]{0,99}$/;
type Props = { params: Promise<{ packId: string }> };

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const [subject, year] = (await params).packId.split("-");
  return { title: `${subject === "sat" ? "SAT" : subject.charAt(0).toUpperCase() + subject.slice(1)} ${year ?? ""}`.trim() };
}

const day = (iso: string) => new Date(iso).toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric", timeZone: "Africa/Addis_Ababa" });

export default async function Paper({ params }: Props) {
  const { packId } = await params;
  if (!PACK_ID.test(packId)) notFound();
  const live = await readLivePaper(await createClient(), packId);
  if (!live) notFound();
  const { row, versions, pack } = live;
  const questions = packQuestions(pack);
  const pictures = questions.filter((q) => q.image).length;
  const round = roundOf(packId);
  const older = versions.filter((v) => v !== row).sort((a, b) => comparePackVersions(b.pack_version, a.pack_version));
  return (
    <>
      <section className="head">
        <div className="paper-head">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={`/subjects/${row.subject_slug}.webp`} alt="" width={60} height={60} />
          <div>
            <h1>{row.subject_title} {row.year}{round > 1 ? `, round ${round}` : ""}</h1>
            <p className="soft">
              {STREAM_NAMES[row.stream] ?? row.stream}, {questions.length} questions{pictures > 0 && `, ${pictures} with a picture`}. Version {row.pack_version}, published {day(row.published_at)}.
              {older.length > 0 && ` Before it: ${older.map((v) => `${v.pack_version} on ${day(v.published_at)}`).join(", ")}.`}
            </p>
          </div>
        </div>
        <Link className="button plain" href="/papers/add">Correct this paper</Link>
      </section>
      <Questions questions={questions} />
    </>
  );
}
