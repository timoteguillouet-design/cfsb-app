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

select 'ok' as anciens_blocage;
