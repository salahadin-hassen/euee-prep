-- A role with no rights, for accounts nobody has vetted yet. Its own
-- migration: Postgres only lets a new enum value be used once it is committed.
alter type public.app_role add value if not exists 'pending';
