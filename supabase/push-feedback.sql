-- =====================================================================
-- CFSB · Rappel du feedback de la semaine (suivi nutrition)
-- À coller dans Supabase > SQL Editor > Run (une seule fois).
-- Nécessite public.push_send et public.push_sent (mise-a-jour.sql).
--   • Au jour et à l'heure choisis ensemble par le coach et l'adhérent
--     (réglage « Rappel du feedback » dans le suivi nutrition : fbDay 1-7, fbHour HH:MM)
--   • Pas de réglage = pas de rappel
--   • Seulement s'il n'a envoyé aucun feedback depuis 5 jours
--   • Une seule fois par membre et par semaine
-- + notifications à chaque réponse sous un feedback (en bas du fichier)
-- =====================================================================

create or replace function public.push_fbremind() returns void
language plpgsql security definer set search_path = public as $$
declare loc timestamp := now() at time zone 'Europe/Paris'; today date := loc::date; hm text := to_char(loc, 'HH24:MI'); r record;
begin
  for r in
    select owner, data from public.docs
     where col = 'chal' and owner is not null
       and coalesce(data->>'on', 'true') <> 'false'
       and coalesce(data->>'fbDay', '') ~ '^[1-7]$' and (data->>'fbDay')::int = extract(isodow from loc)::int
       and coalesce(data->>'fbHour', '') ~ '^\d{2}:\d{2}$'
       and data->>'fbHour' <= hm and (data->>'fbHour')::time > (loc::time - interval '2 hours')
       and not exists (
         select 1 from jsonb_array_elements(case when jsonb_typeof(data->'fb') = 'array' then data->'fb' else '[]' end) f
          where coalesce(f->>'date', '') ~ '^\d{4}-\d{2}-\d{2}$' and (f->>'date')::date > today - 5)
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
select cron.schedule('cfsb-push-fbremind', '*/5 * * * *', $$select public.push_fbremind()$$);

-- Réglage décidé le 12/12 : Marjorie et Marie-Astrid → samedi 8 h 00
update public.docs c set data = c.data || jsonb_build_object('fbDay', 6, 'fbHour', '08:00')
  from public.docs m
 where c.col = 'chal' and coalesce(c.data->>'on', 'true') <> 'false'
   and m.col = 'members' and m.id = c.owner::text
   and (m.data->>'prenom' ilike 'marjorie%' or m.data->>'prenom' ilike 'marie%astrid%')
returning m.data->>'prenom' as prenom, m.data->>'nom' as nom;

-- =====================================================================
-- Réponses aux feedbacks de la semaine
--   • Un coach répond → l'adhérent reçoit une notification
--   • L'adhérent répond → son coach référent + les coachs qui ont déjà
--     répondu sous ce feedback reçoivent une notification
-- =====================================================================
create or replace function public.push_on_fbrep() returns trigger
language plpgsql security definer set search_path = public as $$
declare coach text; f jsonb; r jsonb; oldrep jsonb; dest uuid[];
begin
  if new.col <> 'chal' or tg_op <> 'UPDATE' or new.owner is null then return new; end if;
  coach := coalesce(nullif(new.data->>'coach', ''), new.data->>'by');
  for f in select e from jsonb_array_elements(case when jsonb_typeof(new.data->'fb') = 'array' then new.data->'fb' else '[]' end) e loop
    select x->'rep' into oldrep from jsonb_array_elements(case when jsonb_typeof(old.data->'fb') = 'array' then old.data->'fb' else '[]' end) x
     where x->>'id' = f->>'id' limit 1;
    for r in select e2 from jsonb_array_elements(case when jsonb_typeof(f->'rep') = 'array' then f->'rep' else '[]' end) e2
       where not exists (select 1 from jsonb_array_elements(case when jsonb_typeof(oldrep) = 'array' then oldrep else '[]' end) y
                          where y->>'at' = e2->>'at' and y->>'by' = e2->>'by')
    loop
      if r->>'by' = new.owner::text then
        select array_agg(distinct u::uuid) into dest from (
          select coach as u
          union select e3->>'by' from jsonb_array_elements(f->'rep') e3
        ) t where u ~ '^[0-9a-f-]{36}$' and u <> new.owner::text;
        if dest is not null then
          perform public.push_send(dest, '💬 ' || coalesce(public.nu_first(new.owner), 'Un membre') || ' t''a répondu',
            left(coalesce(r->>'txt', ''), 160), '/?nu=' || new.owner, 'fbrep-' || new.owner);
        end if;
      else
        perform public.push_send(array[new.owner],
          '💬 ' || coalesce(public.nu_first(nullif(r->>'by', '')::uuid), 'Ton coach') || ' a répondu à ton feedback',
          left(coalesce(r->>'txt', ''), 160), '/?nu=' || new.owner, 'fbrep-' || new.owner);
      end if;
    end loop;
  end loop;
  return new;
exception when others then
  return new;   -- une notification ratée ne doit jamais bloquer l'enregistrement
end $$;

drop trigger if exists docs_push_fbrep on public.docs;
create trigger docs_push_fbrep after update on public.docs
for each row when (new.col = 'chal') execute function public.push_on_fbrep();
