-- Fix: a job whose worker died could never be requeued or reclaimed
-- (docs/production-hardening.md, finding DB-2).
--
-- requeue_expired_extraction_pages is a BEFORE UPDATE trigger on
-- extraction_jobs that moves the job's 'processing' pages back to 'queued'.
-- Each page update fired refresh_extraction_job_progress, which updated the
-- same extraction_jobs row that was still being updated, and PostgreSQL
-- aborted the statement ("tuple to be updated was already modified by an
-- operation triggered by the current command"). So any update of a job whose
-- lease had expired failed, including claim_extraction_job reclaiming it.
--
-- The progress counters count only 'completed' and 'failed'/'quota_exhausted'
-- pages. A page update that neither leaves nor enters one of those states
-- cannot change them, so the trigger now skips it. Requeueing moves pages from
-- 'processing' to 'queued' and no longer touches the job row. Counters are
-- unchanged for every other transition. Privileges are kept by CREATE OR
-- REPLACE (see 20261225000000).

create or replace function public.refresh_extraction_job_progress()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'UPDATE'
     and old.job_id = new.job_id
     and old.status not in ('completed', 'failed', 'quota_exhausted')
     and new.status not in ('completed', 'failed', 'quota_exhausted') then
    return new;
  end if;
  update public.extraction_jobs
  set completed_pages = (
        select count(*) from public.extraction_job_pages where job_id = coalesce(new.job_id, old.job_id) and status = 'completed'
      ),
      failed_pages = (
        select count(*) from public.extraction_job_pages where job_id = coalesce(new.job_id, old.job_id) and status in ('failed', 'quota_exhausted')
      ),
      updated_at = now()
  where id = coalesce(new.job_id, old.job_id);
  return coalesce(new, old);
end;
$$;
