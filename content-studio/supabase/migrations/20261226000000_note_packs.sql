-- Study notes: one paid download per subject (Decision 050, docs/study-notes.md).
--
-- One row per published version. The ZIP is `notes/<subject>/<version>.zip` in
-- the private `published-papers` bucket, whose storage policies already let
-- only admins write. Students never read this table: the studio server lists
-- and signs with the service role after checking the lifetime entitlement.
-- Additive only.

create table public.note_packs (
  subject_slug text not null check (subject_slug ~ '^[a-z0-9][a-z0-9-]{0,59}$'),
  version text not null check (version ~ '^[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}$'),
  size_bytes bigint not null check (size_bytes > 0),
  unit_count integer not null check (unit_count > 0),
  published_at timestamptz not null default now(),
  primary key (subject_slug, version)
);

alter table public.note_packs enable row level security;
revoke all on public.note_packs from public, anon, authenticated, service_role;
grant select on public.note_packs to service_role;
grant select, insert, delete on public.note_packs to authenticated;

create policy "admins read notes" on public.note_packs
  for select to authenticated using (public.is_admin_or_owner());
create policy "admins publish notes" on public.note_packs
  for insert to authenticated with check (public.is_admin_or_owner());
create policy "admins withdraw notes" on public.note_packs
  for delete to authenticated using (public.is_admin_or_owner());

create function public.audit_note_packs()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.content_audit_write('note_pack.' || lower(tg_op), 'note_packs',
    coalesce(new.subject_slug, old.subject_slug) || '@' || coalesce(new.version, old.version),
    case when tg_op <> 'INSERT' then to_jsonb(old) end,
    case when tg_op <> 'DELETE' then to_jsonb(new) end);
  return coalesce(new, old);
end;
$$;
revoke execute on function public.audit_note_packs() from public, anon, authenticated, service_role;
create trigger audit_note_packs after insert or update or delete on public.note_packs
  for each row execute function public.audit_note_packs();
