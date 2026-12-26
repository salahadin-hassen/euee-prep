# EUEE Content Studio

Two things in one Next.js app: where a paper is imported, reviewed, approved and published, and the server the student app talks to (`app/api/`). Running the product (payments, students, settings) is the [admin site](../docs/admin-site.md).

```text
Browser      -> Next.js (Vercel) -> Supabase (PostgreSQL, Storage, Auth)
Student app  -> app/api/         -> Supabase
```

## A paper's life

1. An admin imports it, from a JSON file or the private content repository ([content pipeline](../docs/content-pipeline.md)). Every question starts unchecked.
2. An admin assigns reviewers, for the whole paper or a range of questions.
3. A reviewer reads each question, picks the correct answer, edits the explanation, and saves. Saving means both are checked. "Flag & skip" leaves a question for the end.
4. When every question is checked, an admin approves the paper.
5. An admin publishes it. Changed content gets the next version; a stored version is never replaced.

A mistake found later: open the question, "Reopen question", fix it, approve, publish.

## Rules worth knowing

- Every change goes through a database function that checks who is asking. The pages check too, but only the database is trusted.
- Students read exactly the explanation a person saved. A draft nobody checked stops publishing.
- A question the app would refuse (blank or repeated choices) cannot be checked, approved or published.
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
