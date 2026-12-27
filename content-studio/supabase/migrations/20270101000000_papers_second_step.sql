-- Papers need the second sign-in step too, and no change goes unrecorded.
--
-- Deploy the studio that asks for the authenticator code BEFORE applying this:
-- an older one signs in with a password only and could no longer publish.

-- ── Papers ─────────────────────────────────────────────────────────────────
-- Restrictive: added on top of the policies of 20261001000000. The student
-- server uses the service role and is not affected.
create policy "second step" on public.published_papers as restrictive for all to authenticated
  using ((select public.is_verified_admin())) with check ((select public.is_verified_admin()));
create policy "second step for published papers" on storage.objects as restrictive for all to authenticated
  using (bucket_id is distinct from 'published-papers' or (select public.is_verified_admin()))
  with check (bucket_id is distinct from 'published-papers' or (select public.is_verified_admin()));

-- ── History ────────────────────────────────────────────────────────────────
-- Until now a failed entry was only a warning, so a payment or price could
-- change without a trace. Now the change fails with it.
create or replace function public.content_audit_write(
  p_action text, p_entity text, p_key text, p_before jsonb, p_after jsonb
) returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.content_audit_log (actor_id, db_role, action, entity, entity_key, before, after)
  values (
    (select auth.uid()),
    coalesce(nullif((select auth.role()), ''), current_user),
    p_action, p_entity, p_key, p_before, p_after
  );
end;
$$;
