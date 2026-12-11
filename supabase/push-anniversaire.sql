-- =====================================================================
-- CFSB · Notification « Joyeux anniversaire » à 9 h (heure de Paris)
-- À coller dans Supabase > SQL Editor > Run.
--   • Le jour de son anniversaire (date de naissance de sa fiche), chaque membre
--     reçoit une notification de la part de toute l'équipe.
--   • 29 février : envoyée le 28 février les années non bissextiles.
--   • Une seule fois par membre et par an.
-- =====================================================================

create or replace function public.push_bday() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; today date := loc::date;
        md text := to_char(loc, 'MM-DD'); leap boolean; m record;
begin
  if extract(hour from loc) < 9 or extract(hour from loc) >= 12 then return; end if;
  leap := extract(day from (date_trunc('year', loc) + interval '2 months' - interval '1 day')) = 29;
  for m in
    select id, data from public.docs
     where col = 'members' and id ~ '^[0-9a-f-]{36}$'
       and coalesce(data->>'naiss', '') ~ '^\d{4}-\d{2}-\d{2}$'
       and (substr(data->>'naiss', 6, 5) = md or (not leap and md = '02-28' and substr(data->>'naiss', 6, 5) = '02-29'))
       and not exists (select 1 from public.push_sent p where p.id = 'bday:' || id || ':' || to_char(today, 'YYYY'))
  loop
    insert into public.push_sent (id) values ('bday:' || m.id || ':' || to_char(today, 'YYYY')) on conflict do nothing;
    perform public.push_send(array[m.id::uuid],
      '🎂 Joyeux anniversaire ' || coalesce(nullif(trim(m.data->>'prenom'), ''), '') || ' !',
      'Toute l''équipe de CrossFit Samarobriva te souhaite un très joyeux anniversaire et une super journée 🎉',
      '/?bday=1', 'bday-' || m.id);
  end loop;
end $$;
revoke execute on function public.push_bday() from public, anon, authenticated;

select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-push-bday';
select cron.schedule('cfsb-push-bday', '*/5 7-10 * * *', $$select public.push_bday()$$);
