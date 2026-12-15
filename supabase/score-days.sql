-- CFSB · Chargement allégé : scores anciens des autres membres en format compact
-- [id, uid, date, w, val, div, sex, nb_bumps, [dates des commentaires]] — sans notes, séries, fist bumps ni texte des commentaires.
-- Sert aux stats (assiduité, Wrapped, tableaux de bord admin) ; le détail se charge à la demande.
create or replace function public.score_days(p_before text)
returns jsonb language sql security definer set search_path = public stable as $$
  select case when public.is_member() then coalesce((
    select jsonb_agg(jsonb_build_array(id, data->>'uid', data->>'date', coalesce(data->'w', '0'::jsonb), data->>'val', data->>'div', data->>'sex',
             coalesce(jsonb_array_length(case when jsonb_typeof(data->'bumps')='array' then data->'bumps' end),0),
             coalesce((select jsonb_agg(c->'at') from jsonb_array_elements(case when jsonb_typeof(data->'com')='array' then data->'com' else '[]'::jsonb end) c), '[]'::jsonb)))
    from docs where col='scores' and owner <> auth.uid() and data->>'date' < p_before), '[]'::jsonb) else '[]'::jsonb end
$$;
revoke execute on function public.score_days(text) from public, anon;
grant execute on function public.score_days(text) to authenticated;
select 'ok' as score_days;
