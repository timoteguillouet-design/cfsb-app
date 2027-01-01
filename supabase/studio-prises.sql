-- Studio de tournage : liste rapide des exercices qui ont au moins une prise (dossier raw/ du bucket studio).
-- Remplace le listing du stockage, qui expire quand il y a beaucoup de fichiers. Réservé au staff.
create or replace function public.st_dirs()
returns setof text
language sql
security definer
set search_path = public, storage
stable
as $$
  select distinct split_part(o.name, '/', 2)
  from storage.objects o
  where o.bucket_id = 'studio'
    and o.name like 'raw/%/%'
    and public.is_staff();
$$;
revoke all on function public.st_dirs() from public, anon;
grant execute on function public.st_dirs() to authenticated;
select count(*) from public.st_dirs();
