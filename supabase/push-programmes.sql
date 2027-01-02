-- CFSB · Notification quand Timoté active un programme Open Gym pour un membre
-- Activations stockées dans docs (col 'cfg', id 'owp') : data->'pg' = {uid:{pid:{st, n}}}
create or replace function public.push_on_pg() returns trigger
language plpgsql security definer set search_path = public as $$
declare u text; p text; v jsonb; o jsonb;
begin
  if new.col <> 'cfg' or new.id <> 'owp' then return new; end if;
  o := case when tg_op = 'UPDATE' then coalesce(old.data->'pg', '{}'::jsonb) else '{}'::jsonb end;
  for u in select jsonb_object_keys(coalesce(new.data->'pg', '{}'::jsonb)) loop
    for p, v in select * from jsonb_each(new.data->'pg'->u) loop
      if (o->u->p) is null and u ~ '^[0-9a-f-]{36}$'
         and not exists (select 1 from public.push_sent s where s.id = 'pg:' || u || ':' || p || ':' || coalesce(v->>'st', '')) then
        insert into public.push_sent (id) values ('pg:' || u || ':' || p || ':' || coalesce(v->>'st', '')) on conflict do nothing;
        perform public.push_send(array[u::uuid], '🏋️ Nouveau programme',
          'Timoté vient d''activer ton programme ' || coalesce(v->>'n', p) || '. Retrouve-le dans « Moi ».',
          '/?pg=' || p, 'pg-' || u || '-' || p);
      end if;
    end loop;
  end loop;
  return new;
end $$;
revoke execute on function public.push_on_pg() from public, anon, authenticated;
drop trigger if exists docs_push_pg on public.docs;
create trigger docs_push_pg after insert or update on public.docs
for each row when (new.col = 'cfg' and new.id = 'owp') execute function public.push_on_pg();

-- Ventes « Skills » (docs cfg/sks) : lisibles et modifiables par Timoté seul
drop policy if exists docs_read_sks on public.docs;
drop policy if exists docs_ins_sks on public.docs;
drop policy if exists docs_upd_sks on public.docs;
create policy docs_read_sks on public.docs as restrictive for select to authenticated
  using (public.is_boss() or not (col = 'cfg' and id = 'sks'));
create policy docs_ins_sks on public.docs as restrictive for insert to authenticated
  with check (public.is_boss() or not (col = 'cfg' and id = 'sks'));
create policy docs_upd_sks on public.docs as restrictive for update to authenticated
  using (public.is_boss() or not (col = 'cfg' and id = 'sks'));
