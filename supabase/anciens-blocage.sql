-- =====================================================================
-- CFSB · Anciens membres : blocage côté serveur (à lancer après anciens-exterieurs.sql)
--   • Plus aucune notification pour un ancien membre, sauf celles du programme nutrition.
--   • Un ancien membre ne peut lire que ses propres données (records, historique,
--     nutrition) et la config de l'appli : plus de WOD, d'événements, de scores des autres.
--   • Il ne peut écrire que dans ses propres données, et plus de scores ni de commentaires.
-- =====================================================================

create or replace function public.is_anc() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.docs m
                 where m.col = 'members' and m.id = auth.uid()::text
                   and coalesce(m.data->>'anc', '') = 'true')
$$;
grant execute on function public.is_anc() to authenticated;

create or replace function public.push_send(p_uids uuid[], p_title text, p_body text, p_url text, p_tag text, p_kind text default null) returns void
language plpgsql security definer set search_path = public, extensions as $$
declare s text; subs jsonb;
begin
  select decrypted_secret into s from vault.decrypted_secrets where name = 'push_secret' limit 1;
  if s is null then return; end if;
  select coalesce(jsonb_agg(jsonb_build_object('endpoint', d.data->>'endpoint', 'keys', d.data->'keys')), '[]'::jsonb) into subs
    from public.docs d
    join public.docs m on m.col = 'members' and m.id = d.owner::text
   where d.col = 'push' and d.data ? 'endpoint' and (p_uids is null or d.owner = any(p_uids))
     and (coalesce(m.data->>'anc', '') <> 'true' or coalesce(p_tag, '') ~ '^(nu-|bilan-)')
     and (p_kind is null or coalesce(m.data->>(case p_kind when 'ev' then 'notifEv' else 'notifCm' end), 'true') <> 'false');
  if jsonb_array_length(subs) = 0 then return; end if;
  perform net.http_post(
    url     := 'https://cfsb-app-eight.vercel.app/api/push',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', s),
    body    := jsonb_build_object('subs', subs, 'title', p_title, 'body', p_body, 'url', p_url, 'tag', p_tag)
  );
end $$;
revoke execute on function public.push_send(uuid[], text, text, text, text, text) from public, anon, authenticated;

drop policy if exists docs_read_anc   on public.docs;
drop policy if exists docs_insert_anc on public.docs;
drop policy if exists docs_update_anc on public.docs;
drop policy if exists docs_delete_anc on public.docs;

create policy docs_read_anc on public.docs as restrictive for select to authenticated
  using (not public.is_anc() or owner = auth.uid() or (col = 'members' and id = auth.uid()::text) or col = 'cfg');
create policy docs_insert_anc on public.docs as restrictive for insert to authenticated
  with check (not public.is_anc() or (owner = auth.uid() and col not in ('scores', 'seeks', 'notifs')));
create policy docs_update_anc on public.docs as restrictive for update to authenticated
  using (not public.is_anc() or ((owner = auth.uid() or (col = 'members' and id = auth.uid()::text)) and col not in ('scores', 'seeks', 'notifs')));
create policy docs_delete_anc on public.docs as restrictive for delete to authenticated
  using (not public.is_anc() or (owner = auth.uid() and col not in ('scores', 'seeks', 'notifs')));

-- Commentaires et « bravo » : refusés aux anciens membres
create or replace function public.doc_patch(p_col text, p_id text, p_field text, p_add jsonb, p_remove jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare d public.docs; me text := auth.uid()::text; arr jsonb; el jsonb; mine boolean;
begin
  if not public.is_member() then raise exception 'not_member'; end if;
  if public.is_anc() then raise exception 'ancien_membre'; end if;
  if not ((p_col = 'scores' and p_field in ('com','bumps')) or (p_col = 'seeks' and p_field = 'asks')) then
    raise exception 'field_not_allowed';
  end if;
  select * into d from docs where col = p_col and id = p_id for update;
  if not found then raise exception 'not_found'; end if;
  arr := coalesce(d.data->p_field, '[]');
  for el in select * from jsonb_array_elements(coalesce(p_remove, '[]')) loop
    mine := (jsonb_typeof(el) = 'string' and el #>> '{}' = me) or (el->>'u' = me);
    if mine or d.owner = auth.uid() or public.is_staff() then
      arr := coalesce((select jsonb_agg(x) from jsonb_array_elements(arr) x where x <> el), '[]');
    end if;
  end loop;
  for el in select * from jsonb_array_elements(coalesce(p_add, '[]')) loop
    mine := (jsonb_typeof(el) = 'string' and el #>> '{}' = me) or (el->>'u' = me);
    if (mine or public.is_staff()) and not arr @> jsonb_build_array(el) then
      arr := arr || jsonb_build_array(el);
    end if;
  end loop;
  perform set_config('cfsb.rpc', '1', true);
  update docs set data = jsonb_set(data, array[p_field], arr) where col = p_col and id = p_id;
  return arr;
end $$;

select 'ok' as anciens_blocage;
