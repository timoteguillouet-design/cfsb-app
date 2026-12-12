-- =====================================================================
-- CFSB · Rappel du feedback de la semaine (suivi nutrition)
-- À coller dans Supabase > SQL Editor > Run (une seule fois).
-- Nécessite public.push_send et public.push_sent (mise-a-jour.sql).
--   • Le dimanche à partir de 18 h (heure de Paris)
--   • Pour chaque membre dont le challenge nutrition est actif
--   • Seulement s'il n'a envoyé aucun feedback depuis 6 jours
--   • Une seule fois par membre et par dimanche
-- =====================================================================

create or replace function public.push_fbremind() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; today date := loc::date; r record;
begin
  if extract(isodow from loc) <> 7 or extract(hour from loc) < 18 or extract(hour from loc) >= 21 then return; end if;
  for r in
    select owner, data from public.docs
     where col = 'chal' and owner is not null
       and coalesce(data->>'on', 'true') <> 'false'
       and coalesce(data->>'start', '') ~ '^\d{4}-\d{2}-\d{2}$'
       and (data->>'start')::date <= today - 3
       and (data->>'start')::date > today - 100
       and not exists (
         select 1 from jsonb_array_elements(case when jsonb_typeof(data->'fb') = 'array' then data->'fb' else '[]' end) f
          where coalesce(f->>'date', '') ~ '^\d{4}-\d{2}-\d{2}$' and (f->>'date')::date > today - 6)
       and not exists (select 1 from public.push_sent p where p.id = 'fbr:' || docs.owner || ':' || today)
  loop
    insert into public.push_sent (id) values ('fbr:' || r.owner || ':' || today) on conflict do nothing;
    perform public.push_send(array[r.owner], '📝 Ton feedback de la semaine',
      'Poids, énergie, plan suivi : 1 minute pour faire le point avec ton coach.',
      '/?nu=' || r.owner, 'fbr-' || r.owner);
  end loop;
end $$;
revoke execute on function public.push_fbremind() from public, anon, authenticated;

select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-push-fbremind';
select cron.schedule('cfsb-push-fbremind', '*/10 16-19 * * 0', $$select public.push_fbremind()$$);
