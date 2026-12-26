# EUEE Content Studio

Two things in one Next.js app: where the founder reads, adds and corrects the papers students get, and the server the student app talks to (`app/api/`). Running the product (payments, students, settings, making a paper free or hiding it) is the [admin site](../docs/admin-site.md).

```text
Browser      -> Next.js (Vercel) -> Supabase (PostgreSQL, Storage, Auth)
Student app  -> app/api/         -> Supabase
```

Papers are written and checked in the private content repository, with its own tools. The studio starts where that ends (Decision 058).

## Adding or correcting a paper

Open **Add or correct** and give it the finished paper: its question file and its pictures, or the whole folder.

- The file name says which paper it is: `physics-2016.json`, `english-natural-2016.json`, `english-natural-round3-2018.json` for a re-sit. Pictures are `q07.png`, by booklet number. Anything else in the folder stays on the computer.
- The studio checks every question against what the app accepts, and shows what would change: before and after, question by question, or the whole paper when it is new. Checking writes nothing.
- **Publish** gives a new paper version 1.0.0 and a correction the next version. Phones that have the paper get it as an update.

What it refuses, because students' saved answers follow a question's position: taking a question out, or moving one. Correct it where it stands; add new ones at the end.

## Rules worth knowing

- Only owners and admins can open it. The pages check, and so does the database.
- What is published is exactly what was checked, over exactly the version it was compared with. If either changed, it asks to check again.
- A stored version is never replaced.
- Only the production deployment can write. Previews are read-only and hand out no papers.

## Development

```bash
cp .env.example .env.local
npm install
npm run dev
npm run typecheck && npm run lint && npm test && npm run build
npm run test:db    # throwaway local PostgreSQL
```

Set `STUDIO_ALLOW_LOCAL_WRITES=true` to change data from a local run. Never point a local run at the live project.
