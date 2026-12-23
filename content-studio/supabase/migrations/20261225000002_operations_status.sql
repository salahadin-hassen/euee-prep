-- Operations status for administrators (docs/production-hardening.md, OPS-1).
--
-- One read-only function that turns tables the product already keeps into the
-- numbers an operator acts on: payments waiting for review and for how long,
-- source changes waiting for review, extraction jobs whose worker died,
-- refused downloads by reason, and security-relevant changes (roles, price,
-- payment accounts). Counts and ages only: no names, emails, phones,
-- references or amounts paid, so the result is safe to show on a page or to
-- paste into an incident note. Admins and owners only; nothing for anon.

create or replace function public.operations_status()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_status jsonb;
begin
  if not public.is_admin_or_owner() then
    raise exception 'Only administrators can read the operations status' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'generated_at', now(),
    'payments', (
      select jsonb_build_object(
        'waiting', count(*) filter (where status in ('submitted', 'under_review')),
        'waiting_over_24h', count(*) filter (where status in ('submitted', 'under_review') and submitted_at < now() - interval '24 hours'),
        'oldest_waiting_hours', floor(extract(epoch from now() - min(submitted_at) filter (where status in ('submitted', 'under_review'))) / 3600),
        'approved_7d', count(*) filter (where status = 'approved' and decided_at > now() - interval '7 days'),
        'rejected_7d', count(*) filter (where status = 'rejected' and decided_at > now() - interval '7 days'),
        'revoked_7d', count(*) filter (where revoked_at > now() - interval '7 days'))
      from public.purchase_orders),
    'content', jsonb_build_object(
      'pending_source_changes', (select count(*) from public.source_question_changes where status = 'pending'),
      'oldest_pending_change_days', (select floor(extract(epoch from now() - min(created_at)) / 86400)
                                     from public.source_question_changes where status = 'pending'),
      'import_runs_7d', (select coalesce(jsonb_object_agg(result, n), '{}'::jsonb) from (
                           select result, count(*) n from public.source_import_runs
                           where imported_at > now() - interval '7 days' group by result) r),
      'published_papers', (select count(*) from public.published_papers),
      'trial_papers', (select count(distinct p.pack_id) from public.published_papers p
                       join public.paper_access_tiers t on t.pack_id = p.pack_id and t.tier = 'trial'),
      'last_published_at', (select max(published_at) from public.published_papers)),
    'extraction', (
      select jsonb_build_object(
        'stuck', count(*) filter (where status = 'processing' and lease_expires_at < now()),
        'failed_7d', count(*) filter (where status in ('failed', 'quota_exhausted') and updated_at > now() - interval '7 days'))
      from public.extraction_jobs),
    'downloads_24h', (
      select jsonb_build_object(
        'allowed', count(*) filter (where allowed),
        'refused', count(*) filter (where not allowed),
        'refused_by_reason', coalesce(jsonb_object_agg(coalesce(reason, 'unknown'), n) filter (where reason_row), '{}'::jsonb))
      from (
        select allowed, reason, count(*) over (partition by allowed, reason) n,
               (not allowed and row_number() over (partition by allowed, reason) = 1) reason_row
        from public.download_events where at > now() - interval '24 hours') d),
    'security_7d', (
      select jsonb_build_object(
        'role_changes', count(*) filter (where action = 'profile.role_changed'),
        'price_changes', count(*) filter (where action = 'products.update'),
        'payment_account_changes', count(*) filter (where action = 'payment_methods.update'),
        'revocations', count(*) filter (where action = 'purchase_order.revoked'))
      from public.content_audit_log where at > now() - interval '7 days'),
    'accounts', jsonb_build_object(
      'pending_staff_accounts', (select count(*) from public.profiles where role = 'pending'))
  ) into v_status;
  return v_status;
end;
$$;

revoke execute on function public.operations_status() from public, anon;
grant execute on function public.operations_status() to authenticated, service_role;
