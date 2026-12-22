-- Download log and rate limits for the controlled paper download endpoint
-- (lib/paper-download.ts, docs/content-delivery-security.md).
--
-- Additive only: a new table and a new function. Nothing existing changes,
-- and nothing calls the function until CATALOG_DOWNLOAD_MODE=controlled is set
-- on Vercel, so applying this migration alone changes no behaviour.
--
-- Privacy: no IP address or install id is stored, only keyed hashes made by
-- the server (HMAC with a server secret). No account is involved.
--
-- Access: only the service role (the studio server) can write or call the
-- function. Admins can read the log for abuse review. Students and anonymous
-- callers cannot see or touch it.

create table public.download_events (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  pack_id text not null,
  pack_version text not null,
  client_hash text not null,
  install_hash text,
  allowed boolean not null,
  reason text,
  constraint download_events_reason_check
    check (reason is null or reason in ('network_hour', 'install_hour', 'install_day'))
);

create index download_events_client_idx on public.download_events (client_hash, at);
create index download_events_install_idx on public.download_events (install_hash, at)
  where install_hash is not null;
create index download_events_at_idx on public.download_events (at);

alter table public.download_events enable row level security;

create policy "admins can read download events"
  on public.download_events for select to authenticated
  using (public.is_admin_or_owner());

revoke all on public.download_events from public, anon, authenticated;
grant select on public.download_events to authenticated;
-- Rows are written only by record_paper_download (security definer). The
-- service key may read the log, not write or wipe it.
revoke all on public.download_events from service_role;
grant select on public.download_events to service_role;

-- Records one download attempt and says whether it may go ahead.
--
-- Counts only *allowed* downloads in the window, so a client that keeps
-- retrying while blocked is not locked out for longer. A refused attempt is
-- logged at most once a minute per network, so a flood cannot fill the table.
-- The advisory lock serialises concurrent requests from the same network, so
-- a burst cannot slip past the limit.
create or replace function public.record_paper_download(
  p_pack_id text,
  p_pack_version text,
  p_client_hash text,
  p_install_hash text,
  p_network_hour_limit integer,
  p_install_hour_limit integer,
  p_install_day_limit integer
)
returns table (allowed boolean, reason text)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_reason text := null;
begin
  if p_client_hash is null or length(p_client_hash) = 0 then
    raise exception 'client hash required' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtext('download:' || p_client_hash));

  if (select count(*) from download_events e
       where e.client_hash = p_client_hash and e.allowed
         and e.at > now() - interval '1 hour') >= p_network_hour_limit then
    v_reason := 'network_hour';
  elsif p_install_hash is not null and
        (select count(*) from download_events e
          where e.install_hash = p_install_hash and e.allowed
            and e.at > now() - interval '1 hour') >= p_install_hour_limit then
    v_reason := 'install_hour';
  elsif p_install_hash is not null and
        (select count(*) from download_events e
          where e.install_hash = p_install_hash and e.allowed
            and e.at > now() - interval '1 day') >= p_install_day_limit then
    v_reason := 'install_day';
  end if;

  if v_reason is null then
    insert into download_events (pack_id, pack_version, client_hash, install_hash, allowed)
      values (p_pack_id, p_pack_version, p_client_hash, p_install_hash, true);
  elsif not exists (select 1 from download_events e
                     where e.client_hash = p_client_hash and not e.allowed
                       and e.at > now() - interval '1 minute') then
    insert into download_events (pack_id, pack_version, client_hash, install_hash, allowed, reason)
      values (p_pack_id, p_pack_version, p_client_hash, p_install_hash, false, v_reason);
  end if;

  return query select v_reason is null, v_reason;
end;
$$;

revoke all on function public.record_paper_download(text, text, text, text, integer, integer, integer)
  from public, anon, authenticated;
grant execute on function public.record_paper_download(text, text, text, text, integer, integer, integer)
  to service_role;

-- Retention: keep 90 days. Run by hand or from a scheduled job; not automatic.
--   delete from public.download_events where at < now() - interval '90 days';
