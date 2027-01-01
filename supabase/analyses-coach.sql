-- CFSB · Analyses coach (questionnaire santé, InBody, semainier)
-- Visibles uniquement par Timoté (admin), jamais par le membre ni les autres coachs.
drop policy if exists cnote_read on public.docs;
create policy cnote_read on public.docs for select to authenticated using (
  col = 'cnote' and owner <> auth.uid() and public.is_boss()
);
drop policy if exists cnote_insert on public.docs;
create policy cnote_insert on public.docs for insert to authenticated with check (
  col = 'cnote' and owner <> auth.uid() and public.is_boss()
);
drop policy if exists cnote_update on public.docs;
create policy cnote_update on public.docs for update to authenticated
  using (col = 'cnote' and owner <> auth.uid() and public.is_boss())
  with check (col = 'cnote' and owner <> auth.uid() and public.is_boss());
drop policy if exists cnote_delete on public.docs;
create policy cnote_delete on public.docs for delete to authenticated using (
  col = 'cnote' and owner <> auth.uid() and public.is_boss()
);
select policyname from pg_policies where tablename = 'docs' and policyname like 'cnote%';
