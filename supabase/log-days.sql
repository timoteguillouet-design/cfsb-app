-- CFSB · Chargement allégé (400 membres) : pour les coachs, les jours d'activité anciens des carnets des autres
-- membres sont envoyés sous forme compacte [uid, date, imp] (sans le contenu des séances), pour que les stats
-- admin restent justes sans télécharger des dizaines de milliers de séances.
create or replace function public.log_days(p_before text)
returns jsonb language sql security definer set search_path = public stable as $$
  select case when public.is_staff() then coalesce((
    select jsonb_agg(jsonb_build_array(u, d, i)) from (
      select distinct data->>'uid' u, data->>'date' d, coalesce(data->>'imp','') i
      from docs where col='logs' and owner <> auth.uid() and data->>'date' < p_before
    ) t), '[]'::jsonb) else '[]'::jsonb end
$$;
revoke execute on function public.log_days(text) from public, anon;
grant execute on function public.log_days(text) to authenticated;
select 'ok' as log_days;
