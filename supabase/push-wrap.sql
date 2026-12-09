-- =====================================================================
-- CFSB · Notification « Ton année à CFSB » (le Wrapped de fin d'année)
-- À coller dans Supabase > SQL Editor > Run.
--   • Chaque 24 décembre à 11 h (heure de Paris), tous les membres avec les notifications
--     reçoivent « Ton année … à CFSB est prête » (ouvre directement la story dans l'appli).
--   • La story est visible dans « Moi » du 24 décembre au 5 janvier.
-- =====================================================================
create or replace function public.push_wrap() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; y text := to_char(loc, 'YYYY');
begin
  if to_char(loc, 'MM-DD') <> '12-24' or extract(hour from loc) < 11 then return; end if;
  if exists (select 1 from public.push_sent p where p.id = 'wrap:' || y) then return; end if;
  insert into public.push_sent (id) values ('wrap:' || y) on conflict do nothing;
  perform public.push_send(null, '🎁 Ton année ' || y || ' à CFSB est prête',
    'Tes séances, tes records, tes fist bumps… Découvre ton année et partage-la en story 📸', '/?t=wrap', 'wrap-' || y);
end $$;
revoke execute on function public.push_wrap() from public, anon, authenticated;

-- Le 24 décembre, toutes les 5 minutes de 9 h à 12 h UTC : la fonction n'envoie qu'une fois, à partir de 11 h à Paris
select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-push-wrap';
select cron.schedule('cfsb-push-wrap', '*/5 9-12 24 12 *', $$select public.push_wrap()$$);
