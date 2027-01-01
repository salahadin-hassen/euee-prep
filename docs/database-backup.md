# Database backup

`tools/backup/database-backup.sh` makes one encrypted file with every account, order, entitlement, paper list and history row. Student progress is on the phones and is not in it. The files in Storage (published packs, source scans) are not in it either; see [source-material-backup.md](source-material-backup.md).

Status: tested on a throwaway database only (`tools/backup/test-database-backup.sh`). No schedule is switched on yet, and no live backup has been made with it.

## Set up once

1. Make the key pair on a computer you keep, and set a passphrase:

   ```bash
   gpg --quick-gen-key euee-backup default default never
   gpg --armor --export euee-backup > euee-backup-public.asc
   gpg --armor --export-secret-keys euee-backup > euee-backup-private.asc
   ```

2. Keep the private key and its passphrase in two places away from the machine that makes the backups. **Without them no backup can be opened.** The public key can only make backups.
3. On the machine that makes the backups, put the database's connection in `~/.pg_service.conf` under `[euee]` (host, port, user, dbname, `sslmode=require`), and the password in `~/.pgpass` with mode 600. Use the session connection from the Supabase dashboard.
4. `pg_dump` must be at least as new as the server (`select version();`). Point `PG_BIN` at a newer one when it isn't.

## Every night

```bash
PGSERVICE=euee EUEE_BACKUP_KEY=~/euee-backup-public.asc \
  tools/backup/database-backup.sh backup <folder>
```

The dump is read to its end, and must have accounts and the payment tables, before it is encrypted. A failed run writes nothing, deletes nothing and ends with an error, so the schedule must report errors. The newest 30 are kept (`EUEE_BACKUP_KEEP`). Keep a copy away from the machine that makes them.

## Every month

Where the private key is:

```bash
tools/backup/database-backup.sh verify <file>
```

It prints the rows in every table. Compare the orders and entitlements with the admin site.

## Restore

Only into a new, empty Supabase project:

1. Apply every migration in `content-studio/supabase/migrations` up to the version the live database had.
2. Set the connection to the **new** project, then run `tools/backup/database-backup.sh restore <file>`. It refuses a database that has accounts, and a restore that fails changes nothing.
3. Upload the published packs to Storage again, and point the server and the apps at the new project (new keys).

Passwords come back with the accounts. Sign-ins don't, so everyone signs in once more. Staff authenticator codes don't come back either: each staff member sets theirs up again.
