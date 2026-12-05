-- =====================================================================
-- CFSB · base de données Supabase
-- À coller en une fois dans Supabase > SQL Editor > New query > Run
-- =====================================================================

-- 1. Table unique des données de la box ---------------------------------
create table if not exists public.docs (
  col        text        not null,
  id         text        not null,
  owner      uuid,
  data       jsonb       not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  updated_by uuid        default auth.uid(),
  primary key (col, id)
);
create index if not exists docs_col_idx   on public.docs (col);
create index if not exists docs_owner_idx on public.docs (owner);

-- 2. Réglages privés de la box (code d'accès) -----------------------------
create table if not exists public.box_settings (
  k text primary key,
  v text not null
);
insert into public.box_settings (k, v) values ('code', 'CFSBKILLER')
on conflict (k) do nothing;
alter table public.box_settings enable row level security;
-- aucune policy : lisible uniquement via les fonctions ci-dessous

-- 3. Fonctions de rôle ------------------------------------------------------
create or replace function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select data->>'role' from public.docs where col = 'members' and id = auth.uid()::text
$$;
create or replace function public.is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.docs where col = 'members' and id = auth.uid()::text)
$$;
create or replace function public.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.my_role() in ('coach','admin'), false)
$$;
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.my_role() = 'admin', false)
$$;

-- Collections
--  perso (propriétaire) : scores, logs, inj, seeks, prs, bw, notifs
--  staff (coachs)       : wods, events, partners, cfg
--  privées (proprio + coachs) : logs, inj
create or replace function public.col_kind(c text) returns text
language sql immutable as $$
  select case
    when c = 'members' then 'members'
    when c in ('wods','events','partners','cfg') then 'staff'
    when c in ('logs','inj') then 'private'
    when c in ('scores','seeks','prs','bw','notifs') then 'own'
    else 'none' end
$$;

-- 4. Sécurité ligne par ligne -------------------------------------------------
alter table public.docs enable row level security;

drop policy if exists docs_read   on public.docs;
drop policy if exists docs_insert on public.docs;
drop policy if exists docs_update on public.docs;
drop policy if exists docs_delete on public.docs;

create policy docs_read on public.docs for select to authenticated using (
  public.is_member() and (
    public.col_kind(col) in ('members','staff','own')
    or (public.col_kind(col) = 'private' and (owner = auth.uid() or public.is_staff()))
  )
);

create policy docs_insert on public.docs for insert to authenticated with check (
  public.is_member() and (
    (public.col_kind(col) = 'staff' and public.is_staff())
    or (public.col_kind(col) in ('own','private') and (owner = auth.uid() or public.is_staff()))
  )
);

create policy docs_update on public.docs for update to authenticated
using (
  public.is_member() and (
    (public.col_kind(col) = 'members' and (id = auth.uid()::text or public.is_admin()))
    or (public.col_kind(col) = 'staff' and public.is_staff())
    or (public.col_kind(col) in ('own','private') and (owner = auth.uid() or public.is_staff()))
  )
)
with check (
  public.col_kind(col) <> 'members' or id = auth.uid()::text or public.is_admin()
);

create policy docs_delete on public.docs for delete to authenticated using (
  public.is_member() and (
    (public.col_kind(col) = 'staff' and public.is_staff())
    or (public.col_kind(col) in ('own','private') and (owner = auth.uid() or public.is_staff()))
  )
);

-- 5. Garde-fous automatiques ------------------------------------------------
create or replace function public.docs_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare rpc boolean := coalesce(current_setting('cfsb.rpc', true), '') = '1';
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  if tg_op = 'UPDATE' then
    new.owner := old.owner;                       -- le propriétaire ne change jamais
    if not rpc then                               -- commentaires / fist bumps / demandes : via fonctions dédiées
      if new.col = 'scores' then
        new.data := jsonb_set(jsonb_set(new.data, '{com}',   coalesce(old.data->'com',   '[]')),
                                                   '{bumps}', coalesce(old.data->'bumps', '[]'));
      elsif new.col = 'seeks' then
        new.data := jsonb_set(new.data, '{asks}', coalesce(old.data->'asks', '[]'));
      end if;
    end if;
    if new.col = 'members' and not public.is_admin() and not rpc then
      new.data := jsonb_set(new.data, '{role}', coalesce(old.data->'role', '"athlete"'));
    end if;
  end if;
  if new.col = 'members' then
    new.data := new.data - 'email';               -- jamais d'email visible des autres membres
  end if;
  return new;
end $$;

drop trigger if exists docs_guard on public.docs;
create trigger docs_guard before insert or update on public.docs
for each row execute function public.docs_guard();

-- 6. Fonctions appelées par l'appli --------------------------------------------

-- Vérifier le code de la box (avant l'inscription)
create or replace function public.check_box_code(p_code text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.box_settings where k = 'code' and upper(v) = upper(trim(p_code)))
$$;

-- Créer son profil de membre (le tout premier inscrit devient administrateur)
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
  prof := (coalesce(p_profile, '{}') - 'email') || jsonb_build_object('id', uid::text, 'role', r);
  perform set_config('cfsb.rpc', '1', true);
  insert into docs (col, id, owner, data) values ('members', uid::text, uid, prof);
  return prof;
end $$;

-- Ajouter / retirer un élément dans com, bumps ou asks
create or replace function public.doc_patch(p_col text, p_id text, p_field text, p_add jsonb, p_remove jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare d public.docs; me text := auth.uid()::text; arr jsonb; el jsonb; mine boolean;
begin
  if not public.is_member() then raise exception 'not_member'; end if;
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

-- Code de la box : lire / changer (coachs)
create or replace function public.get_box_code() returns text
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_staff() then raise exception 'forbidden'; end if;
  return (select v from box_settings where k = 'code');
end $$;
create or replace function public.set_box_code(p_code text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'forbidden'; end if;
  if length(trim(p_code)) < 6 then raise exception 'too_short'; end if;
  update box_settings set v = trim(p_code) where k = 'code';
end $$;

-- Changer le rôle d'un membre (admin)
create or replace function public.set_role(p_uid text, p_role text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'forbidden'; end if;
  if p_role not in ('athlete','coach','admin') then raise exception 'bad_role'; end if;
  perform set_config('cfsb.rpc', '1', true);
  update docs set data = jsonb_set(data, '{role}', to_jsonb(p_role)) where col = 'members' and id = p_uid;
end $$;

-- Supprimer un compte (soi-même, ou un membre si admin) : données + accès
create or replace function public.delete_member(p_uid text) returns void
language plpgsql security definer set search_path = public, auth as $$
declare u uuid := p_uid::uuid;
begin
  if not (u = auth.uid() or public.is_admin()) then raise exception 'forbidden'; end if;
  perform set_config('cfsb.rpc', '1', true);
  delete from public.docs where owner = u or (col = 'members' and id = p_uid);
  update public.docs set data = jsonb_set(data, '{bumps}',
      coalesce((select jsonb_agg(x) from jsonb_array_elements(data->'bumps') x where x #>> '{}' <> p_uid), '[]'))
    where col = 'scores' and data->'bumps' @> jsonb_build_array(p_uid);
  update public.docs set data = jsonb_set(data, '{com}',
      coalesce((select jsonb_agg(x) from jsonb_array_elements(data->'com') x where x->>'u' <> p_uid), '[]'))
    where col = 'scores' and exists (select 1 from jsonb_array_elements(data->'com') x where x->>'u' = p_uid);
  delete from auth.users where id = u;
end $$;

-- Droits d'exécution
revoke all on function public.join_box(text, jsonb), public.doc_patch(text,text,text,jsonb,jsonb),
  public.get_box_code(), public.set_box_code(text), public.set_role(text,text), public.delete_member(text) from public, anon;
grant execute on function public.check_box_code(text) to anon, authenticated;
grant execute on function public.join_box(text, jsonb), public.doc_patch(text,text,text,jsonb,jsonb),
  public.get_box_code(), public.set_box_code(text), public.set_role(text,text), public.delete_member(text) to authenticated;
grant select, insert, update, delete on public.docs to authenticated;

-- 7. Temps réel (classement qui se met à jour tout seul) ---------------------------
do $$ begin
  alter publication supabase_realtime add table public.docs;
exception when duplicate_object then null; when undefined_object then null; end $$;
alter table public.docs replica identity full;
