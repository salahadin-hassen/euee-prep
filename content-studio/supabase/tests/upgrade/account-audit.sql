-- Read-only account audit for the founder (finding H-1). Run in the Supabase
-- SQL editor after turning off public sign-up. Lists every studio account with
-- the evidence that it is someone you work with. Changes nothing.
--
-- Accounts that signed themselves up before migration 20261223000002 were
-- given 'reviewer' automatically, and the migration deliberately leaves
-- existing roles alone: SQL cannot tell a stranger from a real reviewer.
-- For each row you don't recognise: set its role to 'pending' in the studio,
-- or delete the user in Supabase Auth.
select p.role,
       u.email,
       u.created_at::date                                              as signed_up,
       u.last_sign_in_at::date                                         as last_sign_in,
       (select count(*) from public.review_assignments a where a.reviewer_id = p.id) as assignments,
       (select count(*) from public.project_members m where m.user_id = p.id)        as projects,
       (select count(*) from public.audit_events e where e.actor_id = p.id)          as actions
from public.profiles p
join auth.users u on u.id = p.id
order by (p.role in ('owner', 'admin')) desc,
         (select count(*) from public.review_assignments a where a.reviewer_id = p.id) = 0 desc,
         u.created_at;
