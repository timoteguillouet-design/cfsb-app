-- =====================================================================
-- CFSB · Message hebdo du coach pendant le challenge nutrition (S1 → S12)
-- À coller dans Supabase > SQL Editor > Run (après push-nutrition.sql).
--   • 1 notification par semaine civile, du lundi de départ à la semaine 12
--   • Jour tiré au hasard (fixe pour la semaine) : mardi, mercredi ou jeudi,
--     à 11 h 30 ou 18 h 30 (heure de Paris)
--   • Jamais le jour du rappel de feedback, ni la veille d'un rendez-vous
--   • Titre signé par le coach référent, texte personnalisé avec les chiffres
--     du membre ; un chiffre n'est cité que s'il est positif, sinon message
--     de progression. Même logique que cmText() dans l'appli.
--   • Le lien ouvre le suivi nutrition avec la carte du coach (&cm=semaine)
-- =====================================================================

create or replace function public.cm_text(d jsonb, owner uuid, w int) returns text
language plpgsql stable security definer set search_path = public as $$
declare loc date := (now() at time zone 'Europe/Paris')::date; pr text := coalesce(public.nu_first(owner), '');
        st date := (d->>'start')::date; fb jsonb := case when jsonb_typeof(d->'fb') = 'array' then d->'fb' else '[]' end;
        t text; n int; a numeric; z numeric; fin date; dj int; e0 int; e1 int;
        jours text[] := array['lundi','mardi','mercredi','jeudi','vendredi','samedi','dimanche'];
        mois text[] := array['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre','décembre'];
begin
  if w = 1 then
    return pr || ' 🚀 Bravo pour ta décision. Ton premier feedback est attendu '
      || case when coalesce(d->>'fbDay', '') ~ '^[1-7]$' then jours[(d->>'fbDay')::int] else 'cette semaine' end || '.';
  elsif w = 2 then
    return pr || ', tu en es déjà à ' || (loc - st) || ' jours de challenge. Le plus dur, c''est de commencer, et tu l''as fait ✅';
  elsif w = 3 then
    select count(*) into n from (
      select x->>'plan' p, row_number() over (order by x->>'date' desc) rn,
             sum(case when x->>'plan' = 'oui' then 0 else 1 end) over (order by x->>'date' desc) brk
        from jsonb_array_elements(fb) x) q where brk = 0;
    if n >= 2 then t := 'Tu as suivi ton plan ' || n || ' semaines d''affilée 🔥 C''est exactement comme ça que tu avances.'; end if;
  elsif w = 4 then
    select (array_agg(v order by dt))[1], (array_agg(v order by dt desc))[1] into a, z from (
      select x->>'date' dt, nullif(replace(x->>'w', ',', '.'), '')::numeric v from jsonb_array_elements(coalesce(d->'mes', '[]')) x
      union all select x->>'date', nullif(replace(x->>'w', ',', '.'), '')::numeric from jsonb_array_elements(fb) x) q where v > 0 and dt is not null;
    if z - a <= -0.3 then t := 'Tu as perdu ' || replace(round(a - z, 1)::text, '.', ',') || ' kg depuis le départ, ' || pr || '. Ton corps a déjà commencé à changer.'; end if;
  elsif w = 5 then
    select (array_agg(v order by dt))[1], (array_agg(v order by dt desc))[1], count(*) into e0, e1, n from (
      select x->>'date' dt, (x->>'ene')::int v from jsonb_array_elements(fb) x where coalesce(x->>'ene', '') ~ '^[1-5]$') q;
    if n > 1 and e1 > e0 then t := 'Ton énergie est passée de ' || e0 || '/5 à ' || e1 || '/5 depuis que tu as commencé ⚡'; end if;
  elsif w = 6 then
    return 'Tu as fait la moitié du chemin 👀 Va revoir ta photo de départ : tu vas voir la différence.';
  elsif w = 7 then
    select (x->>'mor')::int into e1 from jsonb_array_elements(fb) x where coalesce(x->>'mor', '') ~ '^[1-5]$' order by x->>'date' desc limit 1;
    if e1 >= 4 then t := 'Tu as noté ton moral à ' || e1 || '/5 dans ton dernier feedback. Garde ce rythme, il te réussit 💪'; end if;
  elsif w = 8 then
    n := jsonb_array_length(fb);
    if n >= 5 then t := 'Tu as envoyé ' || n || ' feedbacks en 8 semaines. Ta régularité fait toute la différence.'; end if;
  elsif w = 9 then
    select (array_agg(v order by dt))[1], (array_agg(v order by dt desc))[1] into a, z from (
      select x->>'date' dt, nullif(replace(x->>'fat', ',', '.'), '')::numeric v from jsonb_array_elements(coalesce(d->'mes', '[]')) x) q where v > 0 and dt is not null;
    if z - a <= -0.3 then t := 'Tu as perdu ' || replace(round(a - z, 1)::text, '.', ',') || ' % de masse grasse depuis le départ, d''après ton dernier bilan 📊'; end if;
  elsif w in (10, 11) then
    select max(x::date) into fin from jsonb_array_elements_text(case when jsonb_typeof(d->'rdv') = 'array' then d->'rdv' else '[]' end) x where x ~ '^\d{4}-\d{2}-\d{2}$';
    dj := fin - loc;
    if w = 10 and dj > 0 then t := 'Plus que 2 semaines pour toi. Ton bilan final est le ' || jours[extract(isodow from fin)::int] || ' ' || extract(day from fin) || ' ' || mois[extract(month from fin)::int] || ' 📅'; end if;
    if w = 11 and dj > 0 and dj <= 21 then t := 'Plus que ' || dj || ' jour' || case when dj > 1 then 's' else '' end || ' avant ton bilan final, ' || pr || '. Tu finis fort ! 🔥'; end if;
  elsif w = 12 then
    return 'C''est ta dernière semaine 🏁 Bientôt, tu compareras ta photo de départ et ta photo d''arrivée. Bravo pour ton parcours.';
  end if;
  return coalesce(t, 'Semaine ' || w || ' sur 12, ' || pr || ' : tu as déjà fait ' || least(100, round((loc - st) / 84.0 * 100)) || ' % du chemin 💪');
end $$;
revoke execute on function public.cm_text(jsonb, uuid, int) from public, anon, authenticated;

create or replace function public.push_cmsg() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; today date := loc::date; hm text := to_char(loc, 'HH24:MI');
        yw text := to_char(loc, 'IYYY-IW'); mon date := date_trunc('week', loc)::date; r record; w int; k int; i int;
        dw int; sl text; dd date; okd boolean; coach text;
begin
  if extract(isodow from loc) not between 2 and 4 then return; end if;
  for r in
    select owner, data from public.docs
     where col = 'chal' and owner is not null and coalesce(data->>'on', 'true') <> 'false'
       and coalesce(data->>'start', '') ~ '^\d{4}-\d{2}-\d{2}$'
       and not exists (select 1 from public.push_sent p where p.id = 'cm:' || docs.owner || ':' || yw)
  loop
    w := floor((today - (r.data->>'start')::date) / 7.0)::int + 1;
    continue when w < 1 or w > 12;
    -- jour + créneau de la semaine : tirage fixe, en évitant le jour du rappel et la veille d'un RDV
    k := abs(hashtext(r.owner::text || yw)) % 6; dw := null;
    for i in 0..5 loop
      dd := mon + ((k + i) % 3) + 1;                       -- mardi, mercredi ou jeudi
      okd := dd >= (r.data->>'start')::date
         and coalesce(r.data->>'fbDay', '0') <> extract(isodow from dd)::text
         and not (jsonb_typeof(r.data->'rdv') = 'array' and (r.data->'rdv') ? (dd + 1)::text);
      if okd then dw := extract(isodow from dd)::int; sl := case when ((k + i) / 3) % 2 = 0 then '11:30' else '18:30' end; exit; end if;
    end loop;
    continue when dw is null or dw <> extract(isodow from loc)::int or hm < sl or hm > to_char((sl::time + interval '2 hours'), 'HH24:MI');
    coach := coalesce(nullif(r.data->>'coach', ''), r.data->>'by');
    insert into public.push_sent (id) values ('cm:' || r.owner || ':' || yw) on conflict do nothing;
    perform public.push_send(array[r.owner],
      '💬 ' || coalesce(case when coach ~ '^[0-9a-f-]{36}$' then public.nu_first(coach::uuid) end, 'Ton coach'),
      public.cm_text(r.data, r.owner, w), '/?nu=' || r.owner || '&cm=' || w, 'cm-' || r.owner);
  end loop;
end $$;
revoke execute on function public.push_cmsg() from public, anon, authenticated;

select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-push-cmsg';
select cron.schedule('cfsb-push-cmsg', '*/5 * * * 2-4', $$select public.push_cmsg()$$);
