-- =====================================================================
-- CFSB · Notifications : équipes, limitations physiques, rappels
-- À coller dans Supabase > SQL Editor > Run (après push-nutrition.sql).
--   • Proposition d'équipe → la personne qui cherche une équipe
--   • Proposition acceptée → la personne ajoutée à l'équipe
--   • Limitation physique signalée → tous les coachs
--   • Rappel mobilité quotidien à l'heure choisie par le membre (si séance pas faite)
--   • Veille d'un rendez-vous nutrition (18 h) → le membre
--   • Le 1er du mois à 11 h : « Ton bilan de … est prêt » (membres actifs le mois précédent)
-- =====================================================================

create or replace function public.ev_name(p text) returns text
language sql stable security definer set search_path = public as $$
  select coalesce(nullif(data->>'n', ''), 'l''événement') from public.docs where col = 'events' and id = p;
$$;
revoke execute on function public.ev_name(text) from public, anon, authenticated;

create or replace function public.push_on_more() returns trigger
language plpgsql security definer set search_path = public as $$
declare u text; staff uuid[];
begin
  if new.col = 'seeks' then
    -- nouvelle proposition d'équipe
    for u in select e #>> '{}' from jsonb_array_elements(case when jsonb_typeof(new.data->'asks') = 'array' then new.data->'asks' else '[]' end) e
      where not exists (select 1 from jsonb_array_elements(case when tg_op = 'UPDATE' and jsonb_typeof(old.data->'asks') = 'array' then old.data->'asks' else '[]' end) x where x = e)
    loop
      if u ~ '^[0-9a-f-]{36}$' and u <> new.owner::text then
        perform public.push_send(array[new.owner], '🤝 ' || coalesce(public.nu_first(u::uuid), 'Quelqu''un') || ' te propose de faire équipe',
          'Pour ' || coalesce(public.ev_name(new.data->>'ev'), 'un événement') || ' · touche pour répondre', '/?t=ev', 'team-' || new.id || '-' || u);
      end if;
    end loop;
    -- proposition acceptée
    for u in select e #>> '{}' from jsonb_array_elements(case when jsonb_typeof(new.data->'team') = 'array' then new.data->'team' else '[]' end) e
      where not exists (select 1 from jsonb_array_elements(case when tg_op = 'UPDATE' and jsonb_typeof(old.data->'team') = 'array' then old.data->'team' else '[]' end) x where x = e)
    loop
      if u ~ '^[0-9a-f-]{36}$' and u <> new.owner::text then
        perform public.push_send(array[u::uuid], '✅ ' || coalesce(public.nu_first(new.owner), 'Ton partenaire') || ' a accepté de faire équipe',
          'Pour ' || coalesce(public.ev_name(new.data->>'ev'), 'un événement') || ' · vous voyez maintenant vos numéros', '/?t=ev', 'teamok-' || new.id || '-' || u);
      end if;
    end loop;
  elsif new.col = 'inj' and new.data->>'active' = 'true'
        and (tg_op = 'INSERT' or coalesce(old.data->>'active', '') <> 'true') then
    select coalesce(array_agg(id::uuid), '{}') into staff from public.docs
     where col = 'members' and data->>'role' in ('coach', 'admin') and id <> new.owner::text;
    if array_length(staff, 1) is not null then
      perform public.push_send(staff, '🩹 ' || coalesce(public.nu_first(new.owner), 'Un membre') || ' a signalé une limitation physique',
        'Zone : ' || coalesce(nullif(new.data->>'zone', ''), 'non précisée') || ' · touche pour adapter sa séance', '/', 'inj-' || new.id);
    end if;
  end if;
  return new;
exception when others then
  return new;   -- une notification ratée ne doit jamais bloquer l'enregistrement
end $$;

drop trigger if exists docs_push_more on public.docs;
create trigger docs_push_more after insert or update on public.docs
for each row when (new.col in ('seeks', 'inj')) execute function public.push_on_more();

-- Rappels programmés (toutes les 5 minutes)
create or replace function public.push_tick() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; today text := to_char(loc, 'YYYY-MM-DD');
        tom text := to_char(loc + interval '1 day', 'YYYY-MM-DD'); r record; k int; pm text;
begin
  -- Rappel mobilité : à l'heure choisie (30 min de marge), une fois par jour, seulement si pas encore faite
  for r in
    select id, data from public.docs
     where col = 'members' and coalesce(data->>'mobRem', '') ~ '^\d{2}:\d{2}$'
       and loc::time - (data->>'mobRem')::time >= interval '0' and loc::time - (data->>'mobRem')::time < interval '30 minutes'
       and not coalesce((data->'mob'->'days') ? today, false)
       and not exists (select 1 from public.push_sent p where p.id = 'mob:' || docs.id || ':' || today)
  loop
    insert into public.push_sent (id) values ('mob:' || r.id || ':' || today) on conflict do nothing;
    perform public.push_send(array[r.id::uuid], '🧘 C''est l''heure de ta mobilité',
      'Quelques minutes pour garder ta routine 💪', '/?t=mob', 'mob-' || today);
  end loop;

  -- Bilan mensuel : le 1er du mois à partir de 11 h, pour ceux qui se sont entraînés le mois précédent
  if extract(day from loc) = 1 and extract(hour from loc) >= 11 then
    pm := to_char(loc - interval '1 day', 'YYYY-MM');
    for r in
      select owner, count(distinct data->>'date') n from public.docs
       where col in ('scores', 'logs') and owner is not null and left(coalesce(data->>'date', ''), 7) = pm
         and not exists (select 1 from public.push_sent p where p.id = 'bilan:' || docs.owner || ':' || pm)
       group by owner
    loop
      insert into public.push_sent (id) values ('bilan:' || r.owner || ':' || pm) on conflict do nothing;
      perform public.push_send(array[r.owner], '📊 Ton bilan de ' || (array['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre','décembre'])[extract(month from loc - interval '1 day')::int] || ' est prêt',
        r.n || ' séance' || case when r.n > 1 then 's' else '' end || ' ce mois-ci · touche pour le voir et le partager en story', '/?t=bilan', 'bilan-' || pm);
    end loop;
  end if;

  -- Veille d'un rendez-vous nutrition, à partir de 18 h
  if extract(hour from loc) >= 18 then
    for r in
      select owner, data from public.docs
       where col = 'chal' and coalesce(data->>'on', 'true') <> 'false' and owner is not null
         and jsonb_typeof(data->'rdv') = 'array' and (data->'rdv') ? tom
         and not exists (select 1 from public.push_sent p where p.id = 'rdv:' || docs.owner || ':' || tom)
    loop
      -- numéro du rendez-vous : même calcul que dans l'appli (Départ = 1, puis RDV 2, 3…)
      select count(distinct d) into k from (
        select jsonb_array_elements_text(r.data->'rdv') d
        union select x->>'date' from jsonb_array_elements(coalesce(r.data->'photos', '[]')) x
        union select x->>'date' from jsonb_array_elements(coalesce(r.data->'plans', '[]')) x
        union select data->>'date' from public.docs where col = 'inbody' and owner = r.owner
      ) t where d is not null and d <> '' and d <= tom;
      insert into public.push_sent (id) values ('rdv:' || r.owner || ':' || tom) on conflict do nothing;
      perform public.push_send(array[r.owner], '📅 Demain, c''est ton rendez-vous ' || case when k <= 1 then 'de départ' else 'n°' || k end,
        'Suivi nutrition CFSB', '/?nu=' || r.owner, 'rdv-' || tom);
    end loop;
  end if;
end $$;
revoke execute on function public.push_tick() from public, anon, authenticated;

select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-push-tick';
select cron.schedule('cfsb-push-tick', '*/5 * * * *', $$select public.push_tick()$$);
