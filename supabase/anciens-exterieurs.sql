-- =====================================================================
-- CFSB · Anciens membres et profils extérieurs (02/01/2027)
--   • anc / ancAt  : ancien membre (service minimum). Seul Timoté (is_boss) peut le poser ou le retirer.
--   • ext / xmob   : profil extérieur (accès comme un membre) et accès mobilité des extérieurs. Seul Timoté.
--   • Codes d'inscription à usage unique pour les extérieurs : créés par Timoté, invalides après la 1re inscription.
-- =====================================================================

-- 1) Protection des champs : reprise de docs_guard (mobilite-essai.sql) + champs réservés à Timoté
create or replace function public.docs_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare rpc boolean := coalesce(current_setting('cfsb.rpc', true), '') = '1'; k text;
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  if tg_op = 'UPDATE' then
    new.owner := old.owner;
    if not rpc then
      if new.col = 'scores' then
        new.data := jsonb_set(jsonb_set(new.data, '{com}',   coalesce(old.data->'com',   '[]')),
                                                   '{bumps}', coalesce(old.data->'bumps', '[]'));
      elsif new.col = 'seeks' then
        new.data := jsonb_set(new.data, '{asks}', coalesce(old.data->'asks', '[]'));
      end if;
    end if;
    if new.col = 'members' and not public.is_admin() and not rpc then
      foreach k in array array['role', 'off', 'offAt', 'cfsbOk', 'mobPaid', 'mobPlan', 'mobSince'] loop
        if old.data ? k then new.data := jsonb_set(new.data, array[k], old.data->k);
        else new.data := new.data - k; end if;
      end loop;
      if old.data ? 'mobTrial' then new.data := jsonb_set(new.data, '{mobTrial}', old.data->'mobTrial'); end if;
    end if;
    if new.col = 'members' and not public.is_boss() and not rpc then
      foreach k in array array['anc', 'ancAt', 'ext', 'xmob'] loop
        if old.data ? k then new.data := jsonb_set(new.data, array[k], old.data->k);
        else new.data := new.data - k; end if;
      end loop;
    end if;
    if new.col = 'chal' and auth.uid() is not null and not public.is_prog() then
      if old.data ? 'coach' then new.data := jsonb_set(new.data, '{coach}', old.data->'coach');
      else new.data := new.data - 'coach'; end if;
    end if;
  elsif new.col = 'members' and not rpc then
    if not public.is_admin() then
      new.data := new.data - 'off' - 'offAt' - 'cfsbOk' - 'mobPaid' - 'mobPlan' - 'mobSince';
    end if;
    if not public.is_boss() then
      new.data := new.data - 'anc' - 'ancAt' - 'ext' - 'xmob';
    end if;
  end if;
  if new.col = 'members' then
    new.data := new.data - 'email';
  end if;
  return new;
end $$;

-- 2) Codes à usage unique pour les extérieurs
create table if not exists public.invites (
  code text primary key,
  note text,
  created_at timestamptz not null default now(),
  used_by uuid,
  used_at timestamptz
);
alter table public.invites enable row level security;
revoke all on public.invites from public, anon, authenticated;

create or replace function public.create_invite(p_note text) returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if not public.is_boss() then raise exception 'not_allowed'; end if;
  loop
    c := 'EXT-' || upper(substr(translate(md5(random()::text || clock_timestamp()::text), '01', ''), 1, 6));
    exit when length(c) = 10 and not exists (select 1 from public.invites where code = c);
  end loop;
  insert into public.invites (code, note) values (c, nullif(trim(coalesce(p_note, '')), ''));
  return c;
end $$;

create or replace function public.list_invites() returns setof public.invites
language sql stable security definer set search_path = public as $$
  select * from public.invites where public.is_boss() order by created_at desc limit 200
$$;

create or replace function public.delete_invite(p_code text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_boss() then raise exception 'not_allowed'; end if;
  delete from public.invites where code = p_code and used_by is null;
end $$;

revoke all on function public.create_invite(text), public.list_invites(), public.delete_invite(text) from public, anon;
grant execute on function public.create_invite(text), public.list_invites(), public.delete_invite(text) to authenticated;

-- 3) Inscription : un code extérieur non utilisé est accepté une seule fois
create or replace function public.check_box_code(p_code text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.box_settings where k in ('code', 'owcode', 'occode') and upper(v) = upper(trim(p_code)))
      or exists (select 1 from public.invites where upper(code) = upper(trim(p_code)) and used_by is null)
$$;

create or replace function public.join_box(p_code text, p_profile jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); r text; prof jsonb; inv text;
begin
  if uid is null then raise exception 'not_logged_in'; end if;
  if exists (select 1 from docs where col = 'members' and id = uid::text) then
    return (select data from docs where col = 'members' and id = uid::text);
  end if;
  if not public.check_box_code(p_code) then raise exception 'bad_code'; end if;
  r := case when exists (select 1 from docs where col = 'members') then 'athlete' else 'admin' end;
  prof := (coalesce(p_profile, '{}') - 'email' - 'ow' - 'oc' - 'ext' - 'xmob' - 'anc' - 'ancAt') || jsonb_build_object('id', uid::text, 'role', r);
  if public.is_owner_code(p_code) then prof := prof || jsonb_build_object('ow', true, 'role', 'athlete'); end if;
  if exists (select 1 from public.box_settings where k = 'occode' and upper(v) = upper(trim(p_code))) then
    prof := prof || jsonb_build_object('oc', true, 'role', 'athlete');
  end if;
  update public.invites set used_by = uid, used_at = now()
    where upper(code) = upper(trim(p_code)) and used_by is null returning code into inv;
  if inv is not null then prof := prof || jsonb_build_object('ext', true, 'role', 'athlete'); end if;
  perform set_config('cfsb.rpc', '1', true);
  insert into docs (col, id, owner, data) values ('members', uid::text, uid, prof);
  return prof;
end $$;

select 'ok' as anciens_exterieurs;
