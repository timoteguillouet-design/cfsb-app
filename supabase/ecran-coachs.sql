-- Écran box : téléversement des vidéos réservé à Timoté, Pierre et Brice (dossier ecran/ du stockage studio). 28/12/2026
drop policy if exists studio_ecran_write on storage.objects;
drop policy if exists studio_ecran_update on storage.objects;
create policy studio_ecran_write on storage.objects for insert to authenticated
  with check (bucket_id = 'studio' and name like 'ecran/%' and auth.uid() in ('712376d4-94cb-444d-a9d9-a5d8e0d3c0c3','442d8d54-b5b3-41e7-b901-23f95d5c0a10','664af75f-8301-49bb-882e-deaec2dedfe0'));
create policy studio_ecran_update on storage.objects for update to authenticated
  using (bucket_id = 'studio' and name like 'ecran/%' and auth.uid() in ('712376d4-94cb-444d-a9d9-a5d8e0d3c0c3','442d8d54-b5b3-41e7-b901-23f95d5c0a10','664af75f-8301-49bb-882e-deaec2dedfe0'));
select policyname from pg_policies where policyname like 'studio_ecran%';
-- Lecture (nécessaire à l'envoi) pour les mêmes comptes
drop policy if exists studio_ecran_read on storage.objects;
create policy studio_ecran_read on storage.objects for select to authenticated
  using (bucket_id = 'studio' and name like 'ecran/%' and auth.uid() in ('712376d4-94cb-444d-a9d9-a5d8e0d3c0c3','442d8d54-b5b3-41e7-b901-23f95d5c0a10','664af75f-8301-49bb-882e-deaec2dedfe0'));
-- Suppression des anciennes vidéos (bouton « Supprimer »), mêmes comptes
drop policy if exists studio_ecran_delete on storage.objects;
create policy studio_ecran_delete on storage.objects for delete to authenticated
  using (bucket_id = 'studio' and name like 'ecran/%' and auth.uid() in ('712376d4-94cb-444d-a9d9-a5d8e0d3c0c3','442d8d54-b5b3-41e7-b901-23f95d5c0a10','664af75f-8301-49bb-882e-deaec2dedfe0'));
