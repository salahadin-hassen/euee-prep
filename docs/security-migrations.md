# Security migrations: review and production procedure

Two security migrations are waiting to be applied to production Supabase
(`kbzxfizxnqzwlnkscdhg`). They are independent of each other: apply, verify
and, if needed, roll back each one separately. **Neither has been applied.
Applying either needs the founder's explicit approval.**

| File | What it does | Risk |
|---|---|---|
| `20261222000001_notification_sender_guard.sql` | Stops any signed-in account from writing notifications into other users' inboxes | Low: changes two function bodies only |
| `20261222000002_content_audit_log.sql` | Adds an append-only log of publishes, role changes, new accounts and review revocations | Low: additive; logging failures never block the change being logged |

The two other pending migrations are not security changes and have their own
procedures:

- `20261222000000_exam_round.sql` (re-sit papers): apply together with the
  studio release that uses it ([deployment-plan.md](deployment-plan.md)).
- `20261222000003_download_events.sql` (download log and limits): see
  [content-delivery-security.md](content-delivery-security.md) §2.

**Do not run `supabase db push`.** It applies every pending local migration at
once. Apply each file on its own in the SQL editor, then, if the Supabase CLI
is used for this project, record it:
`supabase migration repair --status applied <version>`.

## How they were tested

Both run in `npm run test:db`. That builds a throwaway local PostgreSQL 16,
applies all 32 migrations on a stand-in for Supabase's `auth` and `storage`
schemas, and runs 65 access checks. The stand-in's `auth.uid()`,
`auth.role()` and default grants match Supabase's. Nothing touches the real
project.

The review on 2026-12-22 found and fixed four problems before anything was
applied. Each fix has a test that fails without it:

| Problem found | Fix |
|---|---|
| Guard: when there was no user id, the check evaluated to SQL `null`, and `if not (null)` does not raise, so the guard let the caller through. Not exploitable today (anon cannot call the function, and every signed-in user has an id), but it failed open by accident | `coalesce(p_user_id = auth.uid(), false)` |
| Guard: recognised the service role only through the JWT role claim. The studio uses Supabase's newer API keys, where that is less certain | Also accept the database role the API switched to (`current_setting('role') = 'service_role'`); API users cannot set it |
| Audit log: Supabase gives `service_role` full rights on new tables, so anyone holding the service key could insert forged entries | Revoked; `service_role` can only read. Entries are written by a `security definer` function |
| Audit log: the append-only trigger did not cover `TRUNCATE` (row triggers do not fire on it) | Statement-level trigger blocks `TRUNCATE` |

---

## 1. Notification sender guard (`20261222000001`)

### Effect

`create_notification` runs with owner rights (`security definer`). Before this
migration it inserted whatever it was given. Any signed-in account, including
a self-registered one, could put any title and text into any studio user's
notifications. That would be a phishing channel inside the admin tool
(security-review S-11).

After it, the call is allowed only when one of these holds:

1. the notification is for the caller themself (`p_user_id = auth.uid()`);
2. the caller is an owner or admin (`is_admin_or_owner()`);
3. the caller is the service role (the extraction worker routes).

Otherwise it fails with `42501` *"You can only notify yourself"*.

| Caller today | Before | After |
|---|---|---|
| Extraction screen, notifying the signed-in user | Allowed | Allowed (rule 1) |
| `assign_reviewer` (run by an admin) notifying the reviewer | Allowed | Allowed (rule 2) |
| Worker `complete` route (service role) notifying the job creator and reviewers | Allowed | Allowed (rule 3) |
| Any other account, notifying someone else | **Allowed** | Refused |
| Anonymous | Refused (no grant) | Refused |

### Permissions

Unchanged. `create or replace function` keeps the owner, the grants,
`security definer` and `search_path = public`:

| Function | Execute granted to |
|---|---|
| `create_notification(uuid, uuid, uuid, notification_kind, text, text)` | `authenticated` (and `service_role` through Supabase defaults) |
| `create_notification(uuid, uuid, uuid, notification_kind, text, text, uuid)` | `authenticated`, `service_role` |

### Failure mode

If the guard wrongly refused a legitimate caller, the only effect is a missing
notification. The worker route ignores the RPC result, so jobs still complete.
The extraction screen logs the error and carries on. No data is changed or
lost.

### Production procedure (founder, Supabase SQL editor)

1. **Save the current definitions** (rollback copy). Run this and keep the
   output in a file:
   ```sql
   select pg_get_functiondef(p.oid)
   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'create_notification';
   ```
2. **Apply:** paste the whole file and run it once. Both functions are
   replaced in one transaction.
3. **Verify the definition:**
   ```sql
   select pg_get_function_identity_arguments(p.oid) as args, p.prosecdef,
          position('You can only notify yourself' in p.prosrc) > 0 as guarded,
          position('coalesce(p_user_id' in p.prosrc) > 0 as fails_closed
   from pg_proc p where p.proname = 'create_notification';
   ```
   Two rows; `prosecdef`, `guarded` and `fails_closed` all `true`.
4. **Verify the grants are unchanged:**
   ```sql
   select p.oid::regprocedure, has_function_privilege('anon', p.oid, 'execute') as anon,
          has_function_privilege('authenticated', p.oid, 'execute') as authenticated
   from pg_proc p where p.proname = 'create_notification';
   ```
   `anon = false`, `authenticated = true` for both.
5. **Verify behaviour** in the studio:
   - assign a reviewer: the reviewer gets "assigned";
   - start a small extraction: you get "extraction started";
   - when it finishes: you get "completed".
6. If the CLI is used: `supabase migration repair --status applied 20261222000001`.

### Rollback

Run the definitions saved in step 1. They are also in the repo:
`20260914050000_notifications.sql` (6-argument version) and
`20260915000000_review_assignments_provenance.sql` (7-argument version).
Rollback re-opens S-11, so do it only if a legitimate notification path breaks.
No data is involved either way.

---

## 2. Content audit log (`20261222000002`)

### Effect

Adds `public.content_audit_log`, filled by triggers:

| Table | Logged | Stored |
|---|---|---|
| `published_papers` | Every insert, update, delete | The whole catalog row before and after. Metadata only: no question text, no secrets |
| `profiles` | New account, role change, deletion | Profile id and role only. No name, no email |
| `review_assignments` | Every status change, including revocation | Status, reviewer id, project id |

Each entry records:

- the time;
- `actor_id` (`auth.uid()`, or null from the SQL editor or the service role);
- `db_role` (which kind of caller);
- the action, the entity, and the before and after values.

The triggers fire for changes from **any** path: the studio, the SQL editor,
the CLI or the service key. So a change made outside the studio is visible
too.

If writing a log entry fails, the trigger raises a warning and the change
itself goes ahead. The log can never block publishing or sign-up.

### Permissions

| Who | Can |
|---|---|
| Anonymous | Nothing |
| Signed-in reviewer | Nothing (RLS returns no rows) |
| Owner or admin | Read |
| Service role (studio server) | Read only. Cannot insert, update, delete or truncate |
| Database owner (`postgres`, the SQL editor) | Read and insert; **cannot** update, delete or truncate unless they first drop the guard trigger, which is itself a visible schema change |

| Function | Callable by |
|---|---|
| `content_audit_write`, the three `audit_*` trigger functions, `content_audit_log_immutable` | Nobody through the API (execute revoked from `public`, `anon`, `authenticated`); they run only from triggers |

### Cost and performance

There is one extra small insert per publish, role change or assignment change.
These happen a few times a day at most, and the rows are a few hundred bytes.
There is no measurable effect.

### Production procedure (founder, Supabase SQL editor)

1. **Apply:** paste the whole file and run it once. It uses
   `if not exists` / `create or replace` / `drop trigger if exists`
   throughout, so a second run is harmless.
2. **Verify the objects:**
   ```sql
   select tgname, tgrelid::regclass from pg_trigger
   where tgname in ('audit_published_papers', 'audit_profile_roles', 'audit_review_assignment_status',
                    'content_audit_log_immutable', 'content_audit_log_no_truncate')
   order by 1;
   ```
   Five rows.
3. **Verify the permissions:**
   ```sql
   select has_table_privilege('anon', 'public.content_audit_log', 'select')            as anon_read,   -- false
          has_table_privilege('service_role', 'public.content_audit_log', 'insert')   as svc_insert,  -- false
          has_table_privilege('service_role', 'public.content_audit_log', 'truncate') as svc_truncate,-- false
          has_function_privilege('authenticated',
            'public.content_audit_write(text,text,text,jsonb,jsonb)', 'execute')       as api_write;   -- false
   ```
4. **Verify it records**, without leaving anything behind:
   ```sql
   begin;
   update public.published_papers set updated_at = updated_at
     where id = (select id from public.published_papers limit 1);
   select action, entity_key, db_role from public.content_audit_log order by id desc limit 1;
   -- expect: published_paper.update | <pack>@<version> | postgres
   rollback;
   ```
   The `rollback` undoes both the no-op update and the log entry.
5. If the CLI is used: `supabase migration repair --status applied 20261222000002`.

### Reading it

```sql
-- the last 50 changes
select at, action, entity_key, db_role, actor_id from public.content_audit_log order by id desc limit 50;
-- every role change, with who did it
select l.at, l.entity_key as profile, l.before->>'role' as was, l.after->>'role' as now, p.display_name as by
from public.content_audit_log l left join public.profiles p on p.id = l.actor_id
where l.action = 'profile.role_changed' order by l.at desc;
-- anything done outside the studio (no signed-in user)
select at, action, entity_key, db_role from public.content_audit_log where actor_id is null order by at desc;
```

### Rollback

To stop logging but **keep the history**, which is recommended because the
history is evidence:

```sql
begin;
drop trigger if exists audit_published_papers on public.published_papers;
drop trigger if exists audit_profile_roles on public.profiles;
drop trigger if exists audit_review_assignment_status on public.review_assignments;
commit;
```

To remove it completely (loses the history; export it first with
`copy (select * from public.content_audit_log) to stdout with csv header`
via `psql`, or download it from the table editor):

```sql
begin;
drop trigger if exists audit_published_papers on public.published_papers;
drop trigger if exists audit_profile_roles on public.profiles;
drop trigger if exists audit_review_assignment_status on public.review_assignments;
drop function if exists public.audit_published_papers();
drop function if exists public.audit_profile_roles();
drop function if exists public.audit_review_assignment_status();
drop table if exists public.content_audit_log;
drop function if exists public.content_audit_write(text, text, text, jsonb, jsonb);
drop function if exists public.content_audit_log_immutable();
commit;
```

Neither rollback touches published papers, profiles or assignments.

---

## Recommended order

1. Turn off public sign-up and run the account audit
   ([deployment-plan.md](deployment-plan.md)). That removes the main
   population that the guard protects against.
2. Apply **`20261222000002` (audit log)** first. From then on, every later
   change, including step 3, is recorded.
3. Apply **`20261222000001` (guard)**.
4. Do the behaviour checks for both in the studio.

Each step is independent; stopping after any one of them leaves the system
consistent.
