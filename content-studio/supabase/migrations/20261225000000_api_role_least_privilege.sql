-- Least privilege for the API roles (docs/production-hardening.md, finding DB-1).
--
-- Before this migration:
--   * anon (no sign-in) could EXECUTE five SECURITY DEFINER functions:
--     import_manual_questions, revoke_review_assignment and can_edit_question
--     check the caller inside and refuse or answer false; the trigger
--     functions refresh_extraction_job_progress and
--     requeue_expired_extraction_pages cannot be called outside a trigger.
--     So nothing was exposed, but the only barrier was each function's body.
--   * anon held table privileges on nine older tables. Row Level Security
--     with no anon policy returned nothing, but again RLS was the only barrier.
--   * Supabase's default privileges grant EXECUTE on every new public function
--     to anon, so the next function written without a REVOKE would repeat it.
--
-- After: anon and PUBLIC execute none of them; trigger functions are callable
-- by no API role (triggers still fire: PostgreSQL does not check EXECUTE when a
-- trigger runs); anon holds no privilege on these tables; and new functions are
-- not executable by anon or PUBLIC unless a migration grants it.
--
-- Nothing in the app or the studio calls Supabase as anon: the app talks only
-- to the studio's API, and the studio calls these RPCs with a signed-in staff
-- session. Additive in effect (privileges only); no data changes.
-- Rollback: docs/production-hardening.md, "DB-1 rollback".

revoke execute on function public.import_manual_questions(uuid, jsonb, text) from public, anon;
revoke execute on function public.revoke_review_assignment(uuid) from public, anon;
revoke execute on function public.can_edit_question(uuid) from public, anon;
grant execute on function public.import_manual_questions(uuid, jsonb, text) to authenticated, service_role;
grant execute on function public.revoke_review_assignment(uuid) to authenticated, service_role;
grant execute on function public.can_edit_question(uuid) to authenticated, service_role;

revoke execute on function public.refresh_extraction_job_progress() from public, anon, authenticated, service_role;
revoke execute on function public.requeue_expired_extraction_pages() from public, anon, authenticated, service_role;

revoke all on table
  public.extraction_job_pages,
  public.extraction_jobs,
  public.extraction_questions,
  public.extraction_visual_assets,
  public.manual_imports,
  public.notifications,
  public.questions,
  public.review_assignments,
  public.source_documents
from anon;

-- Future functions created by the migration role: not executable by anon or
-- PUBLIC until a migration grants it on purpose. PUBLIC's EXECUTE is a global
-- default, which a per-schema rule cannot remove, so it is revoked globally;
-- authenticated and service_role keep their per-schema grant.
alter default privileges revoke execute on functions from public;
alter default privileges in schema public revoke execute on functions from anon;
