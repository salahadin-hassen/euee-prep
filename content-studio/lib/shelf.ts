/** The papers students can get, arranged as the studio's first page shows them. */
import { latestPerPack } from "./pack-versioning.ts";
import { SUBJECTS_BY_STREAM } from "./subjects.ts";

export interface ShelfPaper { pack_id: string; pack_version: string; subject_title: string; subject_slug: string; stream: string; year: number; question_count: number }
export interface ShelfRow { subject: string; slug: string; years: Map<number, ShelfPaper[]> }
export interface Shelf { papers: number; questions: number; years: number[]; streams: { stream: string; rows: ShelfRow[] }[] }

export const STREAM_NAMES: Record<string, string> = { natural_science: "Natural science", social_science: "Social science" };

export function arrangeShelf(all: readonly ShelfPaper[]): Shelf {
  const papers = latestPerPack(all);
  const years = [...new Set(papers.map((p) => p.year))].sort((a, b) => b - a);
  const streams = Object.entries(SUBJECTS_BY_STREAM).map(([stream, known]) => {
    const here = papers.filter((p) => p.stream === stream);
    // A subject this code does not know is still shown: it is on students' phones.
    const subjects = [...new Set([...known, ...here.map((p) => p.subject_title)])];
    return {
      stream,
      rows: subjects.map((subject) => {
        const mine = here.filter((p) => p.subject_title === subject).sort((a, b) => a.pack_id.localeCompare(b.pack_id));
        return {
          subject,
          slug: subject.toLowerCase(),
          years: new Map(years.map((y) => [y, mine.filter((p) => p.year === y)])),
        };
      }),
    };
  });
  return { papers: papers.length, questions: papers.reduce((n, p) => n + p.question_count, 0), years, streams };
}

/** 2 from `english-2018-natural_science-r2`; 1 for the main sitting. */
export const roundOf = (packId: string) => Number(/-r(\d+)$/.exec(packId)?.[1] ?? 1);
