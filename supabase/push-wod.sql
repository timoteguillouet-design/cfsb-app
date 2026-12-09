-- =====================================================================
-- CFSB · Notification « WOD du jour » à 9 h (heure de Paris)
-- À coller dans Supabase > SQL Editor > Run (après push-rappels.sql).
--   • Chaque matin à 9 h, le WOD du jour est envoyé aux membres qui ont
--     activé les notifications (réglage « Le WOD du jour à 9 h », actif par défaut).
--   • Rien n'est envoyé les jours sans WOD (dimanche, box fermée).
--   • Une seule fois par jour, même si la tâche tourne plusieurs fois.
-- =====================================================================

create or replace function public.push_wod() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; today text := to_char(loc, 'YYYY-MM-DD');
        w jsonb; t text; b text; uids uuid[];
begin
  if extract(hour from loc) < 9 or extract(hour from loc) >= 12 then return; end if;
  if exists (select 1 from public.push_sent p where p.id = 'wod:' || today) then return; end if;

  select data into w from public.docs where col = 'wods' and id = today;
  if w is null then return; end if;
  if jsonb_typeof(w) = 'array' then w := w->0; end if;
  if w is null or jsonb_typeof(w) <> 'object' then return; end if;

  t := nullif(trim(coalesce(w->>'title', '')), '');
  select string_agg(nullif(trim(p->>'t'), ''), ' · ') into b
    from jsonb_array_elements(case when jsonb_typeof(w->'parts') = 'array' then w->'parts' else '[]' end) p;
  b := regexp_replace(coalesce(b, ''), '\s*\n+\s*', ' · ', 'g');
  if length(b) > 170 then b := left(b, 167) || '…'; end if;
  if t is null and b = '' then return; end if;

  select coalesce(array_agg(id::uuid), '{}') into uids from public.docs
   where col = 'members' and id ~ '^[0-9a-f-]{36}$' and coalesce(data->>'notifWod', 'true') <> 'false';

  insert into public.push_sent (id) values ('wod:' || today) on conflict do nothing;
  if array_length(uids, 1) is null then return; end if;
  perform public.push_send(uids, '🔥 WOD du jour' || coalesce(' : ' || t, ''),
    coalesce(nullif(b, ''), 'Le WOD est en ligne, viens voir !'), '/', 'wod-' || today);
end $$;
revoke execute on function public.push_wod() from public, anon, authenticated;

-- Toutes les 5 minutes de 7 h à 11 h UTC : la fonction n'envoie qu'à partir de 9 h à Paris (été comme hiver)
select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-push-wod';
select cron.schedule('cfsb-push-wod', '*/5 7-10 * * *', $$select public.push_wod()$$);
