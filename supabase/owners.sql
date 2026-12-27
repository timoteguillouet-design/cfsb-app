-- =====================================================================
-- CFSB · FIT4LEAD Owners (formation des owners de box), 27/12/2026
-- À coller dans Supabase > SQL Editor > Run (une seule fois).
--   • Les owners s'inscrivent avec un code owner (différent du code de la box) :
--     leur fiche reçoit ow = true.
--   • Un owner ne lit que sa propre fiche et le contenu de la formation (cfg 'owp').
--     Il ne voit rien d'autre de la box (WOD, scores, membres...).
--   • Les owners sont invisibles des membres et des coachs CFSB : Timoté seul les voit.
--   • Un owner ne peut pas retirer lui-même son statut owner.
--   • Politiques « restrictives » : elles s'ajoutent aux règles existantes.
-- =====================================================================

-- Code owner (modifiable par Timoté dans l'appli)
insert into public.box_settings (k, v) values ('owcode', 'OWNERS2027') on conflict (k) do nothing;

create or replace function public.get_owner_code() returns text
language sql stable security definer set search_path = public as $$
  select case when public.is_boss() then (select v from public.box_settings where k = 'owcode') end
$$;

create or replace function public.set_owner_code(p_code text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_boss() then raise exception 'not_allowed'; end if;
  if length(trim(coalesce(p_code, ''))) < 6 then raise exception 'too_short'; end if;
  if exists (select 1 from public.box_settings where k = 'code' and upper(v) = upper(trim(p_code))) then raise exception 'same_as_box'; end if;
  insert into public.box_settings (k, v) values ('owcode', upper(trim(p_code)))
  on conflict (k) do update set v = excluded.v;
end $$;

create or replace function public.is_owner_code(p_code text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.box_settings where k = 'owcode' and upper(v) = upper(trim(p_code)))
$$;

-- Le code owner est accepté à l'inscription, comme le code de la box
create or replace function public.check_box_code(p_code text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.box_settings where k in ('code', 'owcode') and upper(v) = upper(trim(p_code)))
$$;

create or replace function public.join_box(p_code text, p_profile jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); r text; prof jsonb;
begin
  if uid is null then raise exception 'not_logged_in'; end if;
  if exists (select 1 from docs where col = 'members' and id = uid::text) then
    return (select data from docs where col = 'members' and id = uid::text);
  end if;
  if not public.check_box_code(p_code) then raise exception 'bad_code'; end if;
  r := case when exists (select 1 from docs where col = 'members') then 'athlete' else 'admin' end;
  prof := (coalesce(p_profile, '{}') - 'email' - 'ow') || jsonb_build_object('id', uid::text, 'role', r);
  if public.is_owner_code(p_code) then prof := prof || jsonb_build_object('ow', true, 'role', 'athlete'); end if;
  perform set_config('cfsb.rpc', '1', true);
  insert into docs (col, id, owner, data) values ('members', uid::text, uid, prof);
  return prof;
end $$;

create or replace function public.is_ow(i text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.docs m
                 where m.col = 'members' and m.id = i and coalesce(m.data->>'ow', '') = 'true')
$$;
create or replace function public.i_am_ow() returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_ow(coalesce(auth.uid()::text, ''))
$$;

-- Ce qu'un owner a le droit de toucher : sa fiche, ses documents, la formation
create or replace function public.ow_allowed(c text, i text, o uuid) returns boolean
language sql stable set search_path = public as $$
  select (c = 'members' and i = auth.uid()::text) or o = auth.uid() or (c = 'cfg' and i = 'owp')
$$;

-- Une fiche owner (et ses documents) est cachée de tous sauf de lui-même et de Timoté
create or replace function public.ow_hidden(c text, i text, o uuid, d jsonb) returns boolean
language sql stable security definer set search_path = public as $$
  select case
    when c = 'members' then i <> coalesce(auth.uid()::text, '') and coalesce(d->>'ow', '') = 'true'
    else o is not null and o is distinct from auth.uid() and public.is_ow(o::text)
  end
$$;

drop policy if exists docs_read_owners   on public.docs;
drop policy if exists docs_insert_owners on public.docs;
drop policy if exists docs_update_owners on public.docs;
drop policy if exists docs_delete_owners on public.docs;

create policy docs_read_owners on public.docs as restrictive for select to authenticated
  using (public.is_boss() or (not public.ow_hidden(col, id, owner, data) and (not public.i_am_ow() or public.ow_allowed(col, id, owner))));
create policy docs_insert_owners on public.docs as restrictive for insert to authenticated
  with check (public.is_boss() or not public.i_am_ow() or (col <> 'cfg' and public.ow_allowed(col, id, owner)));
create policy docs_update_owners on public.docs as restrictive for update to authenticated
  using (public.is_boss() or (not public.ow_hidden(col, id, owner, data) and (not public.i_am_ow() or (col <> 'cfg' and public.ow_allowed(col, id, owner)))));
create policy docs_delete_owners on public.docs as restrictive for delete to authenticated
  using (public.is_boss() or (not public.ow_hidden(col, id, owner, data) and not public.i_am_ow()));

-- Un owner ne peut pas enlever son statut owner de sa fiche
create or replace function public.ow_keep() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.col = 'members' and coalesce(old.data->>'ow', '') = 'true' and not public.is_boss() then
    new.data := new.data || jsonb_build_object('ow', true, 'role', 'athlete');
  end if;
  return new;
end $$;
drop trigger if exists docs_ow_keep on public.docs;
create trigger docs_ow_keep before update on public.docs for each row execute function public.ow_keep();

revoke all on function public.get_owner_code(), public.set_owner_code(text) from public, anon;
grant execute on function public.get_owner_code(), public.set_owner_code(text) to authenticated;

-- Vérification : doit renvoyer 4 lignes
select policyname from pg_policies where policyname like '%owners%';
