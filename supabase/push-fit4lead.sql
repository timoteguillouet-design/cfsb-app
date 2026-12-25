-- =====================================================================
-- CFSB · Notifications push FIT4LEAD (coaching en ligne)
-- À coller dans Supabase > SQL Editor > Run (une seule fois).
-- Nécessite public.push_send (mise-a-jour.sql) et public.nu_first (push-nutrition.sql).
--   • Lundi 8 h : « Ta semaine X est ouverte » (+ mention du test du mois en S1, 4, 8, 12, 16, 20, 24)
--   • Jour de séance, 9 h : « Ta séance du jour t'attend » si elle n'est pas encore faite
--   • Commentaire de Timoté sur une séance, un test, un bilan ou un bloc bonus → le client
-- Rien n'est envoyé aux membres de la box : seulement aux clients FIT4LEAD (data.oc = true).
-- =====================================================================

-- Date prévue d'une séance : date déplacée par le client, sinon lundi / mercredi / jeudi / samedi
create or replace function public.oc_planned(p_start date, p_day jsonb, w int, i int) returns date
language sql immutable as $$
  select coalesce(
    case when coalesce(p_day->>(w || '-' || i), '') ~ '^\d{4}-\d{2}-\d{2}$' then (p_day->>(w || '-' || i))::date end,
    p_start + (w - 1) * 7 + (array[0, 2, 3, 5])[i + 1]);
$$;

create or replace function public.push_tick_oc() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; today date := (now() at time zone 'Europe/Paris')::date;
        r record; st date; w int; mx int; ww int; i int; due boolean;
begin
  if extract(hour from loc) < 8 or extract(hour from loc) >= 21 then return; end if;
  for r in
    select id, data from public.docs
     where col = 'members' and data->>'oc' = 'true'
       and coalesce(data->>'ocStart', '') ~ '^\d{4}-\d{2}-\d{2}$'
  loop
    begin
      st := (r.data->>'ocStart')::date;
      if today < st then continue; end if;
      mx := case when r.data->>'ocP2' = 'true' then 24 else 12 end;
      w := (today - st) / 7 + 1;
      if w > mx then continue; end if;

      -- Nouvelle semaine (le jour de démarrage de chaque semaine)
      if (today - st) % 7 = 0 and not exists (select 1 from public.push_sent p where p.id = 'ocw:' || r.id || ':' || today) then
        insert into public.push_sent (id) values ('ocw:' || r.id || ':' || today) on conflict do nothing;
        perform public.push_send(array[r.id::uuid],
          '🗓️ Ta semaine ' || case when w > 12 then w - 12 else w end || ' est ouverte',
          case when w in (1, 4, 8, 12, 16, 20, 24) then 'Au programme : tes séances et le test du mois 🏁'
               else 'Tes séances de la semaine t''attendent · 30 min max' end,
          '/', 'ocw-' || r.id || '-' || w);
      end if;

      -- Séance du jour pas encore faite (une fois par jour, à partir de 9 h)
      if extract(hour from loc) >= 9 and not exists (select 1 from public.push_sent p where p.id = 'ocs:' || r.id || ':' || today) then
        due := false;
        for ww in greatest(1, w - 1) .. w loop
          for i in 0 .. 3 loop
            if public.oc_planned(st, r.data->'ocDay', ww, i) = today
               and not exists (select 1 from public.docs l where l.col = 'logs' and l.owner = r.id::uuid
                                and l.data->'oc'->>'w' = ww::text and l.data->'oc'->>'i' = i::text) then
              due := true;
            end if;
          end loop;
        end loop;
        if due then
          insert into public.push_sent (id) values ('ocs:' || r.id || ':' || today) on conflict do nothing;
          perform public.push_send(array[r.id::uuid], '💪 Ta séance du jour t''attend',
            '30 minutes max, chez toi · touche pour la lancer', '/', 'ocs-' || r.id || '-' || today);
        end if;
      end if;
    exception when others then
      null;   -- un client en erreur ne bloque pas les autres
    end;
  end loop;
end $$;
revoke execute on function public.push_tick_oc() from public, anon, authenticated;

-- Commentaire de Timoté (ou d'un autre que le client) → le client
create or replace function public.push_on_oc_cm() returns trigger
language plpgsql security definer set search_path = public as $$
declare c jsonb;
begin
  if new.owner is null or not (new.data ? 'oc' or new.data ? 'ot' or new.data ? 'ob' or new.data ? 'oz') then return new; end if;
  for c in
    select e from jsonb_array_elements(case when jsonb_typeof(new.data->'cm') = 'array' then new.data->'cm' else '[]' end) e
     where coalesce(e->>'by', '') <> new.owner::text
       and not exists (select 1 from jsonb_array_elements(case when tg_op = 'UPDATE' and jsonb_typeof(old.data->'cm') = 'array' then old.data->'cm' else '[]' end) x
                        where x->>'at' = e->>'at' and x->>'by' = e->>'by')
  loop
    perform public.push_send(array[new.owner],
      '💬 ' || coalesce(public.nu_first(nullif(c->>'by', '')::uuid), 'Timoté') || ' a commenté ' ||
        case when new.data ? 'ob' then 'ton bilan' when new.data ? 'ot' then 'ton test' when new.data ? 'oz' then 'ton bloc bonus' else 'ta séance' end,
      left(coalesce(c->>'txt', ''), 160), '/', 'occm-' || new.id);
  end loop;
  return new;
exception when others then
  return new;   -- une notification ratée ne doit jamais bloquer l'enregistrement
end $$;

drop trigger if exists docs_push_oc on public.docs;
create trigger docs_push_oc after insert or update on public.docs
for each row when (new.col = 'logs') execute function public.push_on_oc_cm();

select cron.unschedule(jobid) from cron.job where jobname = 'fit4lead-push-tick';
select cron.schedule('fit4lead-push-tick', '*/15 * * * *', $$select public.push_tick_oc()$$);
