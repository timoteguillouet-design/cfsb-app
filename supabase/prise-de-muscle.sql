-- =====================================================================
-- CFSB · Programme « Prise de muscle » (36 vidéos sur 16 semaines) — 01/01/2027
-- À coller dans Supabase > SQL Editor > Run. Ne supprime aucune donnée.
--   • Notification à 8 h le jour où une vidéo se débloque (suivis avec data.pm = true)
--   • Rappel au coach le jour des bilans InBody des semaines 5, 10 et 16 (9 h)
--   • Message hebdo du coach S1 → S16, même esprit que le challenge perte de gras
--     (mardi, mercredi ou jeudi, 11 h 30 ou 18 h 30 ; jamais la même semaine qu'un message du challenge)
-- =====================================================================

create or replace function public.pm_title(k int) returns text
language sql immutable as $$
  select (array[
    'Prendre du muscle : ce qui se passe vraiment',
    'Ton vrai pourquoi',
    'Ton bilan de départ',
    'Calculer tes besoins',
    'Tes performances guident ta prise de muscle',
    'La patience : 500 grammes par mois',
    'Les protéines en prise de muscle',
    'Les glucides, ton carburant',
    'Tes mouvements de référence',
    'Les bonnes graisses',
    'Ta première montée',
    'Manger, c’est aussi un entraînement',
    'Manger plus quand tu n’as pas faim',
    'Lire ton InBody : muscle ou gras ?',
    'La règle des +40 g',
    'Quand la balance ne bouge pas',
    'Avant, pendant, après l’entraînement',
    'Récupérer pour grandir',
    'Petit déjeuner et collations qui comptent',
    'Ton entourage et les repas de famille',
    'Smoothies et gainers maison',
    'Progresser en force : la surcharge progressive',
    'Bilan semaine 10 : ajuster ton plan',
    'Accepter de prendre un peu de gras',
    'Repas types et préparation du dimanche',
    'Manger en déplacement',
    'Les compléments utiles, et les autres',
    'Tenir quand la motivation baisse',
    'Gérer un écart sans tout casser',
    'Cardio et prise de muscle',
    'Alcool, resto, soirées',
    'Te comparer à toi-même',
    'Stabiliser pour garder tes résultats',
    'Garder ta force après le programme',
    'Ton plan pour la suite',
    'Regarde le chemin parcouru'
  ])[k];
$$;

create or replace function public.pm_off(k int) returns int
language sql immutable as $$ select (array[0, 2, 4, 7, 9, 11, 14, 16, 18, 21, 23, 25, 28, 31, 35, 38, 42, 45, 49, 52, 56, 59, 63, 66, 70, 73, 77, 80, 84, 87, 91, 94, 98, 101, 105, 108])[k]; $$;

create or replace function public.pm_wk(k int) returns int
language sql immutable as $$ select (array[1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 15, 15, 16, 16])[k]; $$;

create or replace function public.push_pm_tick() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; today date := loc::date; r record; k int; st date; w int; coach text;
begin
  if extract(hour from loc) < 8 then return; end if;
  for r in
    select owner, data from public.docs
     where col = 'chal' and owner is not null and data->>'pm' = 'true'
       and coalesce(data->>'on', 'true') <> 'false'
       and coalesce(nullif(data->>'pmStart', ''), data->>'start', '') ~ '^\d{4}-\d{2}-\d{2}$'
  loop
    st := coalesce(nullif(r.data->>'pmStart', ''), r.data->>'start')::date;
    for k in 1..36 loop
      if st + public.pm_off(k) = today
         and not exists (select 1 from public.push_sent p where p.id = 'pv:' || r.owner || ':' || k) then
        insert into public.push_sent (id) values ('pv:' || r.owner || ':' || k) on conflict do nothing;
        perform public.push_send(array[r.owner], '💪 Nouvelle vidéo prise de muscle',
          'Semaine ' || public.pm_wk(k) || ' · ' || public.pm_title(k), '/?nu=' || r.owner || '&pv=' || k, 'pv-' || r.owner || '-' || k);
      end if;
    end loop;
    -- Rappel au coach : bilan InBody des semaines 5, 10 et 16
    if extract(hour from loc) >= 9 then
      foreach w in array array[5, 10, 16] loop
        coach := coalesce(nullif(r.data->>'coach', ''), r.data->>'by');
        if st + w * 7 = today and coach ~ '^[0-9a-f-]{36}$'
           and not exists (select 1 from public.push_sent p where p.id = 'pvib:' || r.owner || ':' || w) then
          insert into public.push_sent (id) values ('pvib:' || r.owner || ':' || w) on conflict do nothing;
          perform public.push_send(array[coach::uuid], '📊 Bilan InBody semaine ' || w,
            coalesce(public.nu_first(r.owner), 'Ton adhérent') || ' arrive en semaine ' || w || ' de sa prise de muscle : c''est le moment de son InBody.',
            '/?nu=' || r.owner, 'pvib-' || r.owner || '-' || w);
        end if;
      end loop;
    end if;
  end loop;
end $$;
revoke execute on function public.push_pm_tick() from public, anon, authenticated;

create or replace function public.pm_text(d jsonb, owner uuid, w int) returns text
language plpgsql stable security definer set search_path = public as $$
declare loc date := (now() at time zone 'Europe/Paris')::date; pr text := coalesce(public.nu_first(owner), '');
        st date := coalesce(nullif(d->>'pmStart', ''), d->>'start')::date;
        fb jsonb := case when jsonb_typeof(d->'fb') = 'array' then d->'fb' else '[]' end;
        t text; n int; a numeric; z numeric; e0 int; e1 int;
begin
  if w = 1 then
    return pr || ' 💪 C''est parti pour 16 semaines. Première étape : ton InBody de départ et ton semainier, pour savoir exactement d''où tu pars.';
  elsif w = 2 then
    return pr || ', déjà ' || (loc - st) || ' jours de prise de muscle. Ce qui va faire la différence maintenant, c''est la régularité, repas après repas.';
  elsif w = 3 then
    select count(*) into n from (
      select sum(case when x->>'plan' = 'oui' then 0 else 1 end) over (order by x->>'date' desc) brk
        from jsonb_array_elements(fb) x) q where brk = 0;
    if n >= 2 then t := 'Tu as suivi ton plan ' || n || ' semaines d''affilée 🔥 C''est comme ça que le muscle se construit.'; end if;
  elsif w in (4, 12) then
    select (array_agg(v order by dt))[1], (array_agg(v order by dt desc))[1] into a, z from (
      select x->>'date' dt, nullif(replace(x->>'w', ',', '.'), '')::numeric v from jsonb_array_elements(coalesce(d->'mes', '[]')) x
      union all select x->>'date', nullif(replace(x->>'w', ',', '.'), '')::numeric from jsonb_array_elements(fb) x) q
      where v > 0 and dt is not null and dt >= st::text;
    if z - a >= 0.3 then t := 'Tu as pris ' || replace(round(z - a, 1)::text, '.', ',') || ' kg depuis le départ, ' || pr || '. '
      || case when w = 4 then 'Ton InBody de la semaine 5 nous dira combien c''est du muscle 💪' else 'Regarde tes charges : c''est là que ça se voit 🏋️' end; end if;
  elsif w = 5 then
    return 'Semaine 5, ' || pr || ' : c''est ton deuxième bilan InBody 📊 On vérifie que tu prends du muscle, et on ajuste si besoin.';
  elsif w = 6 then
    select (array_agg(v order by dt))[1], (array_agg(v order by dt desc))[1], count(*) into e0, e1, n from (
      select x->>'date' dt, (x->>'ene')::int v from jsonb_array_elements(fb) x where coalesce(x->>'ene', '') ~ '^[1-5]$') q;
    if n > 1 and e1 > e0 then t := 'Ton énergie est passée de ' || e0 || '/5 à ' || e1 || '/5 depuis le départ ⚡ Ton corps a ce qu''il lui faut.'; end if;
  elsif w = 7 then
    select (x->>'mor')::int into e1 from jsonb_array_elements(fb) x where coalesce(x->>'mor', '') ~ '^[1-5]$' order by x->>'date' desc limit 1;
    if e1 >= 4 then t := 'Tu as noté ton moral à ' || e1 || '/5 dans ton dernier feedback. Garde ce rythme, il te réussit 💪'; end if;
  elsif w = 8 then
    return 'Mi-parcours 👀 Retente un de tes trois mouvements de référence cette semaine : c''est là que tu vois si ta prise de muscle marche.';
  elsif w = 9 then
    n := jsonb_array_length(fb);
    if n >= 5 then t := 'Tu as envoyé ' || n || ' feedbacks depuis le départ. Ta régularité fait toute la différence.'; end if;
  elsif w = 10 then
    return 'Semaine 10 : troisième InBody 📊 On regarde la tendance avec ton coach et on règle les 6 dernières semaines.';
  elsif w = 11 then
    return pr || ', plus que 6 semaines. C''est maintenant que la régularité paie 🔥';
  elsif w = 13 then
    return 'Dernière ligne droite : 4 semaines. Collations prêtes, séances calées, et on finit fort 💪';
  elsif w = 15 then
    return 'Cette semaine, prépare ta stabilisation avec ton coach, pour garder tout ce que tu as construit.';
  elsif w = 16 then
    return 'C''est ta dernière semaine 🏁 InBody final et comparaison avec ton départ. Bravo pour ton parcours, ' || pr || '.';
  end if;
  return coalesce(t, 'Semaine ' || w || ' sur 16, ' || pr || ' : tu as déjà fait ' || least(100, round((loc - st) / 112.0 * 100)) || ' % du chemin 💪');
end $$;
revoke execute on function public.pm_text(jsonb, uuid, int) from public, anon, authenticated;

create or replace function public.push_pmsg() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; today date := loc::date; hm text := to_char(loc, 'HH24:MI');
        yw text := to_char(loc, 'IYYY-IW'); mon date := date_trunc('week', loc)::date; r record; w int; k int; i int;
        dw int; sl text; dd date; okd boolean; coach text; st date;
begin
  if extract(isodow from loc) not between 2 and 4 then return; end if;
  for r in
    select owner, data from public.docs
     where col = 'chal' and owner is not null and data->>'pm' = 'true' and coalesce(data->>'on', 'true') <> 'false'
       and coalesce(nullif(data->>'pmStart', ''), data->>'start', '') ~ '^\d{4}-\d{2}-\d{2}$'
       and not exists (select 1 from public.push_sent p where p.id in ('pmm:' || docs.owner || ':' || yw, 'cm:' || docs.owner || ':' || yw))
  loop
    st := coalesce(nullif(r.data->>'pmStart', ''), r.data->>'start')::date;
    w := floor((today - st) / 7.0)::int + 1;
    continue when w < 1 or w > 16;
    k := abs(hashtext(r.owner::text || yw || 'pm')) % 6; dw := null;
    for i in 0..5 loop
      dd := mon + ((k + i) % 3) + 1;
      okd := dd >= st
         and coalesce(r.data->>'fbDay', '0') <> extract(isodow from dd)::text
         and not (jsonb_typeof(r.data->'rdv') = 'array' and (r.data->'rdv') ? (dd + 1)::text);
      if okd then dw := extract(isodow from dd)::int; sl := case when ((k + i) / 3) % 2 = 0 then '11:30' else '18:30' end; exit; end if;
    end loop;
    continue when dw is null or dw <> extract(isodow from loc)::int or hm < sl or hm > to_char((sl::time + interval '2 hours'), 'HH24:MI');
    coach := coalesce(nullif(r.data->>'coach', ''), r.data->>'by');
    insert into public.push_sent (id) values ('pmm:' || r.owner || ':' || yw) on conflict do nothing;
    perform public.push_send(array[r.owner],
      '💬 ' || coalesce(case when coach ~ '^[0-9a-f-]{36}$' then public.nu_first(coach::uuid) end, 'Ton coach'),
      public.pm_text(r.data, r.owner, w), '/?nu=' || r.owner || '&pvw=' || w, 'pmm-' || r.owner);
  end loop;
end $$;
revoke execute on function public.push_pmsg() from public, anon, authenticated;

select cron.unschedule(jobid) from cron.job where jobname in ('cfsb-push-pm', 'cfsb-push-pmsg');
select cron.schedule('cfsb-push-pm', '*/15 * * * *', $$select public.push_pm_tick()$$);
select cron.schedule('cfsb-push-pmsg', '*/5 * * * 2-4', $$select public.push_pmsg()$$);
