-- Écran box : les coachs (pas seulement Timoté) peuvent téléverser les vidéos de l'écran (dossier ecran/ du stockage studio). 28/12/2026
drop policy if exists studio_ecran_write on storage.objects;
drop policy if exists studio_ecran_update on storage.objects;
create policy studio_ecran_write on storage.objects for insert to authenticated
  with check (bucket_id = 'studio' and name like 'ecran/%' and public.is_staff());
create policy studio_ecran_update on storage.objects for update to authenticated
  using (bucket_id = 'studio' and name like 'ecran/%' and public.is_staff());
select policyname from pg_policies where policyname like 'studio_ecran%';
