-- CFSB · Analyses coach (questionnaire santé, InBody, semainier)
-- Visibles uniquement par le staff qui suit le membre (coach référent, Timoté, Pierre), jamais par le membre lui-même.
drop policy if exists cnote_read on public.docs;
create policy cnote_read on public.docs for select to authenticated using (
  col = 'cnote' and owner <> auth.uid() and public.is_staff() and public.nu_can(owner)
);
drop policy if exists cnote_insert on public.docs;
create policy cnote_insert on public.docs for insert to authenticated with check (
  col = 'cnote' and owner <> auth.uid() and public.is_staff() and public.nu_can(owner)
);
drop policy if exists cnote_update on public.docs;
create policy cnote_update on public.docs for update to authenticated
  using (col = 'cnote' and owner <> auth.uid() and public.is_staff() and public.nu_can(owner))
  with check (col = 'cnote' and owner <> auth.uid() and public.is_staff() and public.nu_can(owner));
drop policy if exists cnote_delete on public.docs;
create policy cnote_delete on public.docs for delete to authenticated using (
  col = 'cnote' and owner <> auth.uid() and public.is_staff() and public.nu_can(owner)
);
select policyname from pg_policies where tablename = 'docs' and policyname like 'cnote%';
