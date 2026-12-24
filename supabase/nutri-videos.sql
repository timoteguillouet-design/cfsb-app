-- =====================================================================
-- CFSB · Programme vidéo du challenge nutrition (24 vidéos, 2 par semaine)
-- À coller dans Supabase > SQL Editor > Run (une seule fois). Ne supprime aucune donnée.
--   • Compartiment 'nutri' : vidéos finales, lisibles dans l'appli, écrites par le staff
--   • Notification à 8 h le jour où une vidéo se débloque (membres dont le programme est activé)
-- =====================================================================

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('nutri', 'nutri', true, 209715200, array['video/mp4', 'image/jpeg', 'text/vtt'])
on conflict (id) do nothing;

drop policy if exists nutri_write on storage.objects;
create policy nutri_write on storage.objects for insert to authenticated with check (bucket_id = 'nutri' and public.is_staff());
drop policy if exists nutri_update on storage.objects;
create policy nutri_update on storage.objects for update to authenticated using (bucket_id = 'nutri' and public.is_staff());
drop policy if exists nutri_delete on storage.objects;
create policy nutri_delete on storage.objects for delete to authenticated using (bucket_id = 'nutri' and public.is_staff());

create or replace function public.nv_title(k int) returns text
language sql immutable as $$
  select (array[
    'Ce que tu manges compte autant que tes WODs',
    'Ton vrai pourquoi',
    'Ton assiette avec ta main',
    'Mesurer tes progrès sans la balance',
    'Les protéines, combien et où',
    'Ne jamais rater deux fois de suite',
    'L’eau et ce que tu bois',
    'Une habitude à la fois',
    'Les glucides et tes séances',
    'Quand ta tête dit « c’est trop dur »',
    'Bien manger quand tu manques de temps',
    'Une mauvaise semaine n’efface rien',
    'Le sommeil, ta première récup',
    'Te comparer à toi-même',
    'Les pièges du quotidien',
    'Manger sous le coup des émotions',
    'Lire une étiquette',
    'Ton entourage et la box',
    'Alcool, resto, soirées',
    'Devenir quelqu’un qui prend soin de soi',
    'Les compléments : utile ou pas',
    'Tenir quand la motivation baisse',
    'Ton plan pour la suite',
    'Regarde le chemin parcouru'
  ])[k];
$$;

-- Même calendrier que l'appli : vidéo 1 au départ, vidéo 2 trois jours après, puis une semaine par paire
create or replace function public.push_nv_tick() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; today date := (now() at time zone 'Europe/Paris')::date;
        r record; k int; st date;
begin
  if extract(hour from loc) < 8 then return; end if;
  for r in
    select owner, data from public.docs
     where col = 'chal' and owner is not null and data->>'vid' = 'true'
       and coalesce(data->>'on', 'true') <> 'false' and coalesce(data->>'start', '') ~ '^\d{4}-\d{2}-\d{2}$'
  loop
    st := (r.data->>'start')::date;
    for k in 1..24 loop
      if st + (((k - 1) / 2) * 7 + ((k - 1) % 2) * 3) = today
         and not exists (select 1 from public.push_sent p where p.id = 'nv:' || r.owner || ':' || k) then
        insert into public.push_sent (id) values ('nv:' || r.owner || ':' || k) on conflict do nothing;
        perform public.push_send(array[r.owner], '🎬 Nouvelle vidéo dans ton programme',
          'Semaine ' || ((k + 1) / 2) || ' · ' || public.nv_title(k), '/?nu=' || r.owner || '&nv=' || k, 'nv-' || r.owner || '-' || k);
      end if;
    end loop;
  end loop;
end $$;
revoke execute on function public.push_nv_tick() from public, anon, authenticated;

select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-push-nv';
select cron.schedule('cfsb-push-nv', '*/15 * * * *', $$select public.push_nv_tick()$$);
