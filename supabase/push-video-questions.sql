-- =====================================================================
-- CFSB · Questions sous les vidéos du programme nutrition (27/12/2026)
-- Données : docs.col = 'chal', data->'nvq' = { "v3": [{by, at, txt}, ...], "e2": [...] }
--   • L'adhérent pose une question → son coach référent + les coachs
--     qui ont déjà répondu sous cette vidéo reçoivent une notification
--   • Un coach répond → l'adhérent reçoit une notification
-- Nécessite public.push_send et public.nu_first (déjà en place).
-- =====================================================================
create or replace function public.push_on_nvq() returns trigger
language plpgsql security definer set search_path = public as $$
declare coach text; k text; lst jsonb; oldlst jsonb; m jsonb; dest uuid[]; lab text;
begin
  if new.col <> 'chal' or tg_op <> 'UPDATE' or new.owner is null then return new; end if;
  if jsonb_typeof(new.data->'nvq') <> 'object' then return new; end if;
  if (new.data->'nvq') is not distinct from (old.data->'nvq') then return new; end if;
  coach := coalesce(nullif(new.data->>'coach', ''), new.data->>'by');
  for k, lst in select key, value from jsonb_each(new.data->'nvq') loop
    if jsonb_typeof(lst) <> 'array' then continue; end if;
    oldlst := case when jsonb_typeof(old.data->'nvq') = 'object' then old.data->'nvq'->k else null end;
    lab := case when k like 'e%' then 'la vidéo e-learning ' || substr(k, 2) else 'la vidéo ' || substr(k, 2) end;
    for m in select e from jsonb_array_elements(lst) e
       where not exists (select 1 from jsonb_array_elements(case when jsonb_typeof(oldlst) = 'array' then oldlst else '[]' end) y
                          where y->>'at' = e->>'at' and y->>'by' = e->>'by')
    loop
      if m->>'by' = new.owner::text then
        select array_agg(distinct u::uuid) into dest from (
          select coach as u
          union select e3->>'by' from jsonb_array_elements(lst) e3
        ) t where u ~ '^[0-9a-f-]{36}$' and u <> new.owner::text;
        if dest is not null then
          perform public.push_send(dest, '💬 Question de ' || coalesce(public.nu_first(new.owner), 'un membre') || ' sur ' || lab,
            left(coalesce(m->>'txt', ''), 160), '/?nu=' || new.owner, 'nvq-' || new.owner);
        end if;
      else
        perform public.push_send(array[new.owner],
          '💬 ' || coalesce(public.nu_first(nullif(m->>'by', '')::uuid), 'Ton coach') || ' a répondu à ta question',
          left(coalesce(m->>'txt', ''), 160), '/?nu=' || new.owner, 'nvq-' || new.owner);
      end if;
    end loop;
  end loop;
  return new;
exception when others then
  return new;   -- une notification ratée ne doit jamais bloquer l'enregistrement
end $$;

drop trigger if exists docs_push_nvq on public.docs;
create trigger docs_push_nvq after update on public.docs
for each row when (new.col = 'chal') execute function public.push_on_nvq();

select tgname from pg_trigger where tgname in ('docs_push_nvq', 'docs_push_fbrep');
