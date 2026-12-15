-- CFSB · Témoignage vidéo : un adhérent peut déposer UNIQUEMENT son témoignage (fichier tm…) dans SON dossier du stockage « inbody ».
create policy inbody_write_tem on storage.objects for insert to authenticated
with check (bucket_id = 'inbody' and public.is_member() and (storage.foldername(name))[1] = auth.uid()::text and storage.filename(name) like 'tm%');
