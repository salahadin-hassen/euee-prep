# Content ownership and provenance

Status: **design.** Nothing in this document is built yet, except what the
"Already recorded" table lists.

## Why

If a competitor copies EUEE Prep's questions, the founder has to show three
things to Google Play, a hosting company or a court:

1. **What is ours.** The national exam questions themselves come from public
   exam papers. The work EUEE Prep adds is the value: transcription,
   corrections, explanations, diagrams and verification.
2. **That we had it first.** Dated, tamper-evident records of what was
   published and when.
3. **That they took ours.** Their copy matches the parts we added, not just
   the public exam text.

A provenance system makes those three things quick to show, with records
made at the time rather than rebuilt after a dispute.

## Rule: no fake content

Earlier drafts of the content-protection docs suggested "canary questions":
deliberately altered wording or invented distractors used as fingerprints.
**That is withdrawn.** EUEE Prep does not insert fake questions, wrong
answers, misleading distractors or any other deliberate error into study
material, for any purpose. Students revise from this content for a national
exam.

The evidence comes instead from work that is genuinely ours and already in
the content (see "Evidence of copying without altering content" below).

## Already recorded (verified in the schema)

| Fact | Where |
|---|---|
| Which PDF a project was extracted from: file name, size, **SHA-256**, uploader, time | `source_documents` |
| Who verified each question, and when | `questions.verified_by`, `verified_at` |
| Every question status change (unverified, verified, flagged) | `audit_events`, by trigger |
| Reviewer assignments and their status | `review_assignments` |
| Every publish, change or removal of a published paper, with who and when, append-only | `content_audit_log` (migration `20261222000002`, **not yet applied**) |
| SHA-256 of every source file on the laptop | Backup manifest, [source-material-backup.md](source-material-backup.md) |
| Each published pack's own checksum (FNV) | inside `content-pack.json` |

## What is missing

| Need | Gap |
|---|---|
| Original source of each paper | No record of who issued the paper, exam session, edition, or where the copy came from |
| Rights | No record of the legal basis for using each source |
| Editorial changes | Edits to question text, choices, answer or explanation overwrite the old value; only status changes are logged |
| Explanation authorship | No record of whether an explanation was drafted by the AI extraction, written by an editor, or drafted then edited |
| Integrity of what was published | No cryptographic hash of each published ZIP, and no independent timestamp |

## Design

### 1. Source register (one row per source document)

Extend `source_documents` with a companion table `source_provenance`, to keep
the existing upload flow unchanged:

| Column | Example | Notes |
|---|---|---|
| `source_document_id` | FK | One-to-one |
| `issuer` | "Ethiopian national exam authority" | The body that set the exam |
| `exam_session` | "EUEE 2017 (E.C. 2009)" | Both calendars, to avoid ambiguity |
| `stream`, `subject` | | Matches the project |
| `acquired_from` | "Printed booklet, scanned by founder" / "school library copy" | How we got this copy |
| `acquired_on` | date | |
| `rights_basis` | `public_exam_unverified`, `permission_granted`, `own_work`, `licensed` | **Starts as `public_exam_unverified` for every national paper** |
| `rights_evidence` | link or file reference | A permission letter, licence or legal opinion, kept privately |
| `notes` | | |

The rights question has **not been answered**. Whether Ethiopian national
exam papers can be republished commercially, and under what conditions, needs
advice from an Ethiopian lawyer. This document does not give legal advice.
The register makes the current position explicit instead of assumed. It also
shows which papers would need attention if the answer turns out to be
restrictive.

### 2. Question revision history

New append-only table `question_revisions`, filled by a trigger on
`questions` for every change to `question_text`, `choices`,
`correct_answer` or `explanation`:

| Column | Notes |
|---|---|
| `question_id`, `revision` | Revision number per question |
| `at`, `actor_id` | `auth.uid()` or the worker |
| `fields_changed` | e.g. `{explanation}` |
| `before`, `after` | The changed fields only |
| `change_kind` | `extraction`, `correction_of_source`, `editorial`, `explanation_written`, `explanation_edited` |
| `reason` | Free text, required for `correction_of_source` |

It is append-only in the same way as `content_audit_log`: a trigger refuses
updates and deletes, and only admins can read it. Its volume is small: about
4,000 questions and a few revisions each.

`correction_of_source` matters most. When an editor fixes a genuine error in
the official paper (a misprint, a wrong key), the revision records the
original, the correction and the reason. Those corrections are real
improvements, and they are distinctive. A copy that carries them came from
EUEE Prep, not from the official paper.

### 3. Explanation authorship

Add `explanation_origin` to `questions`, set by the studio rather than typed
by hand:

| Value | Set when |
|---|---|
| `none` | No explanation |
| `ai_draft` | Created by the extraction pipeline and not edited |
| `ai_draft_edited` | An editor changed an AI draft |
| `editor` | Written by an editor from scratch |
| `source` | Taken from an official answer booklet (rare) |

Also add `explanation_author` (profile id) for `editor` and
`ai_draft_edited`.

This is honest bookkeeping, and it matters legally. Text written or
substantially edited by people is the strongest part of the copyright claim.
Unedited machine output may get weaker protection in many jurisdictions.
Knowing which is which shows where editorial effort adds the most protection.

### 4. Published content manifest (cryptographic)

At every publish, after the ZIP is uploaded, append one entry to a
**manifest**:

```json
{"seq": 53, "at": "2027-01-10T08:00:00Z",
 "pack_id": "biology-2017-natural_science", "pack_version": "1.0.1",
 "zip_sha256": "…", "content_checksum": "…", "question_count": 80,
 "source_sha256": ["…"], "prev": "<sha256 of entry 52>"}
```

- **Hash chain:** each entry includes the hash of the previous one. Changing
  or removing an old entry breaks every later hash, so the whole history is
  tamper-evident.
- **Signature:** sign each entry with the Ed25519 publishing key proposed in
  [content-delivery-security.md](content-delivery-security.md) §4. The key
  lives only in the production environment. A preview cannot publish, so it
  cannot sign either.
- **Independent timestamp:** once a day (or at each publish), timestamp the
  newest entry hash:
  - **OpenTimestamps**: free; anchors the hash in the Bitcoin blockchain;
    anyone can verify it without trusting EUEE Prep or a company.
  - **RFC 3161 timestamp authority**: e.g. FreeTSA (free) or a commercial
    TSA; a signed receipt that is widely accepted as evidence.

  Use both: they cost nothing and fail independently.
- **Storage:**
  - a `published_manifest` table (append-only, like the audit log);
  - an export to the backup set;
  - optionally a **private** Git repository as a third copy.

  Only hashes are stored, never question text, so the manifest itself gives
  nothing away.

**What it proves:** that a specific ZIP, and therefore specific questions,
explanations and corrections, existed in EUEE Prep's hands **no later than**
the timestamp. Anyone can check it, and nobody can backdate it.

**What it does not prove:**

- that EUEE Prep wrote the content;
- that EUEE Prep had the rights to the source;
- that a competitor copied, rather than independently transcribed the same
  public paper.

Points 2 and 3 above, and the source register, cover those.

### 5. Evidence of copying without altering content

These fingerprints already exist and cost nothing:

| Fingerprint | Why it identifies EUEE Prep's copy |
|---|---|
| Explanations | Original prose. Verbatim or lightly paraphrased explanations are the clearest evidence. |
| Recorded corrections of source errors | The official paper has the error; a copy that has our fix came from us |
| Transcription choices | How formulas, units, chemical notation and tables were typed out; independent transcriptions differ |
| Redrawn diagrams | Our diagram files and their exact rendering |
| Question order, ids and versioning | e.g. a re-sit paper split into a separate pack with the `-r1` suffix |
| Download log | A burst of downloads of every paper from one network shortly before a competitor's release |

**Comparison tool (proposed, P2):** a studio-only script that normalises text
(case, whitespace, punctuation), splits it into overlapping word sequences,
and reports what share of a suspected copy matches our explanations and our
corrections, as opposed to the public question stems. It produces a report
an editor can check by hand. It needs no change to any content.

**Rejected:**

- Fake questions, wrong answers, invented distractors: harms students, and
  the founder ruled it out.
- Per-install invisible watermarks (zero-width characters, whitespace
  patterns):
  - they change the bytes of the content for each download, which breaks
    caching and shared checksums;
  - they can upset screen readers and search;
  - copiers strip them easily.

  Not worth it unless the measures above prove insufficient.

## Rollout

| Step | Work | Depends on |
|---|---|---|
| 1 | Fill the source register for the 52 published papers (spreadsheet first, table later): issuer, session, where the copy came from, `rights_basis = public_exam_unverified` | Founder; no code |
| 2 | Ask an Ethiopian IP lawyer about republishing national exam papers and about protecting the added explanations | Founder; legal fees vary, budget a one-off consultation |
| 3 | Snapshot today: hash the 52 published ZIPs, write the first manifest (entries 1–52), timestamp it with OpenTimestamps and FreeTSA | One-off script; read-only on production |
| 4 | `question_revisions` trigger and `explanation_origin` column (migration plus studio form changes, with tests like the audit log) | Founder approval for a migration |
| 5 | Publish-time manifest entry, signature and daily timestamp | The signing key (delivery doc §4) |
| 6 | Comparison tool | When there is a suspected copy to check |

### Step 3 commands (founder, any machine)

```bash
mkdir -p ~/euee-content-backup/published/$(date +%F) && cd "$_"
curl -s https://<studio>/api/published-papers > catalog.json
# download each paper with its download_url from catalog.json, then:
sha256sum *.zip > zip-sha256.txt
sha256sum zip-sha256.txt catalog.json > manifest-root.txt
pip install opentimestamps-client && ots stamp manifest-root.txt   # creates manifest-root.txt.ots
# RFC 3161 (FreeTSA):
openssl ts -query -data manifest-root.txt -sha256 -cert -out manifest-root.tsq
curl -s -H 'Content-Type: application/timestamp-query' --data-binary @manifest-root.tsq \
  https://freetsa.org/tsr > manifest-root.tsr
```

Keep the ZIPs, the hash files and both receipts with the backup set. Run
`ots upgrade manifest-root.txt.ots` a day later, to store the full Bitcoin
proof.

## Cost

| Item | Cost |
|---|---|
| Register, revision history, manifest table | Free (a few MB in Supabase) |
| OpenTimestamps, FreeTSA | Free |
| Commercial RFC 3161 TSA (optional) | From about $0 to a few dollars a month at this volume |
| Legal consultation (Ethiopia) | One-off; get a quote |
