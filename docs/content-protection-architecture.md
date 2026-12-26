# Content protection architecture

The target design for protecting EUEE Prep's content, from the original scans to the student's phone. It respects the product's limits:
- no student accounts
- offline use for as long as a student needs
- low bandwidth
- cheap infrastructure
- inexpensive phones

Status of each part: **in code** (committed locally, tested), **written** (migration or design ready, not applied), or **proposed**.

## Principles

1. **Different assets, different permissions.** Source scans and working files are private to the founder. Drafts are visible to admins and assigned reviewers. Published packs go to students. These are never the same storage or the same rules.
2. **Content that reaches the phone can be copied.** The aim is to make bulk copying slow, noisy and provable, not to pretend it's impossible.
3. **Every write is decided on the server, by the database where possible.** Nothing relies on hiding a button.
4. **Fail closed, but never fail offline.** A security check may stop a download; it may never stop a downloaded paper from opening.
5. **Nothing changes for installed apps** without a path that keeps them working.

## Layers

```
┌ Origin (founder only) ─────────────────────────────────────────────┐
│ ~/projects/euee-papers-*  scans, transcriptions, build.py          │
│ → encrypted container + encrypted off-site backup (proposed, P0)   │
│ → never in git: .gitignore + repo-hygiene test (in code)           │
└────────────────────────────────────────────────────────────────────┘
          │ admin uploads / builds packs
┌ Studio (Next.js + Supabase) ───────────────────────────────────────┐
│ Accounts: invite-only (founder P0), admin MFA (proposed P1)        │
│ Drafts: RLS per assignment (verified, 42 checks)                   │
│ Previews: fail-closed read-only (in code)                          │
│ Audit: workflow events (live) + content_audit_log (written)        │
│ Notifications: sender guard (written)                              │
│ Publishing: admin only, versioned, never overwrites (in code)      │
│ Signing: Ed25519 over each pack (proposed P1b)                     │
└────────────────────────────────────────────────────────────────────┘
          │ private bucket
┌ Delivery ──────────────────────────────────────────────────────────┐
│ Catalog: metadata only (proposed P1)                               │
│ Download: per-paper endpoint, rate limits per IP and install,      │
│           log, 302 to a 60 s signed URL (proposed P1)              │
│ Optional Play Integrity verdict → higher limits (proposed P2)      │
└────────────────────────────────────────────────────────────────────┘
          │ HTTPS
┌ Phone ─────────────────────────────────────────────────────────────┐
│ Checksum + validator + one transaction (live)                      │
│ Signature check: log, later enforce (proposed P1b)                 │
│ App-private SQLite; progress split from content, content excluded  │
│ from backup (proposed P2); Keystore encryption (proposed P2)       │
└────────────────────────────────────────────────────────────────────┘
          │
┌ Evidence ──────────────────────────────────────────────────────────┐
│ Provenance: revisions, authorship, signed + timestamped manifest   │
│ Download logs tie bulk copies to IPs and installs (P1)             │
│ Terms of use and copyright notice in the app and the packs (P1)    │
└────────────────────────────────────────────────────────────────────┘
```

## Origin protection (P0, founder)

- **Encrypted container.** Move `~/projects/euee-papers-*` into an encrypted volume: a LUKS file container (`cryptsetup`) or VeraCrypt. Full-disk encryption is better, but needs a reinstall. Moving files is the founder's step; I haven't moved or changed them.
- **Encrypted off-site backup.** For example `restic` to two destinations: an external drive and a cloud bucket (Backblaze B2, or Google Drive through rclone). About 150 MB, so effectively free (see the roadmap).
  - Run a weekly backup, and a restore test every month.
  - Keep the restic password in a password manager, not on the laptop.
- **Version history.** A *private* git repository per year folder, or one for all of them (`git init` locally, optionally pushed to a private GitHub repository). This protects against accidental edits and deletions. It must never be the public `euee-prep` repository.
- **Provenance.** Each subject folder already has `build.py` and `review.html`. Add a `PROVENANCE.md` per year: where each scan came from, its watermark owner, and who solved and reviewed it. This matters if a copyright dispute ever comes up.

## Studio protection

| Control | State |
|---|---|
| Public sign-up off; reviewers by invitation | Founder (dashboard) |
| Reviewer picker shows email as well as display name | **Proposed, P1**, small UI change. Prevents impersonation even if sign-up is ever reopened. |
| Admin MFA (Supabase TOTP), enforced in the database: `is_admin_or_owner()` also requires `auth.jwt()->>'aal' = 'aal2'` | **Proposed, P1.** Needs an enrolment screen first; rolling it out before every admin has enrolled would lock admins out. |
| Notification sender guard | Written, tested |
| Content audit log (catalog, roles, assignments) | Written, tested |
| Preview deployments read-only | In code, tested |
| Daily backups of the database | Founder: Supabase Pro, or a scheduled `pg_dump` from a trusted machine |
| Two-person approval: publishing needs a second admin to approve | **Future (P2).** Worth it once there are two or more admins. Until then it would block every publish. The audit log covers single-admin accountability meanwhile. |

## Delivery protection

See [content-delivery-security.md](content-delivery-security.md):
- the per-paper download endpoint, with rate limits and logs
- signed packs
- Play Integrity as a bonus for passing installs, never a hard gate

## Phone protection

See [content-delivery-security.md](content-delivery-security.md) §5. Nothing changes before P1, because the API is the easier route.

## Evidence and deterrence

- **Provenance, not canaries.** An earlier draft proposed "canary questions" (deliberate wording changes or invented distractors). **Withdrawn:** EUEE Prep never alters study material to fingerprint it. The evidence comes from work that is genuinely ours:
  - original explanations;
  - recorded corrections of errors in the official papers;
  - transcription choices and redrawn diagrams;
  - a hash-chained, signed and independently timestamped manifest of every published pack.

  See [content-provenance.md](content-provenance.md).
- **Copyright notice.** Ship a `NOTICE.txt` entry in each pack ZIP, and show a notice on the app's About screen. **Not a new field inside `content-pack.json`:** the app rebuilds the checksum from the fields it knows, so any new field would make every installed app reject the pack. See content-delivery-security.md §7. Add terms of use forbidding redistribution, linked from the store listing.
- **What it achieves.** Provenance records plus download logs turn "they copied us" from a suspicion into something you can show Google Play or a court.
