-- CFSB · Défi 10 ans : participations visibles uniquement par leur auteur, les coachs et l'admin
create or replace function public.col_kind(c text) returns text
language sql immutable as $$
  select case
    when c = 'members' then 'members'
    when c = 'wods' then 'prog'
    when c in ('events','partners') then 'admin'
    when c = 'cfg' then 'staff'
    when c in ('chal','inbody','sems') then 'nutri'
    when c in ('logs','inj','mail','errs','avap') then 'private'
    when c in ('push') then 'self'
    when c in ('scores','seeks','prs','bw','notifs') then 'own'
    else 'none' end
$$;

drop policy if exists avap_read on storage.objects;
create policy avap_read on storage.objects for select to authenticated using (
  bucket_id = 'avap' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_staff())
);

select public.col_kind('avap') as avap, public.col_kind('scores') as scores, public.col_kind('logs') as logs;
