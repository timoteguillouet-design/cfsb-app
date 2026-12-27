-- CFSB · FIT4LEAD coaching en ligne : code d'inscription dédié (27/12/2026)
-- Un client inscrit avec ce code est marqué oc = true dès l'inscription (visible par Timoté seul).
insert into public.box_settings (k, v) values ('occode', 'FIT4LEAD2027') on conflict (k) do nothing;

create or replace function public.get_oc_code() returns text
language sql stable security definer set search_path = public as $$
  select case when public.is_boss() then (select v from public.box_settings where k = 'occode') end
$$;
create or replace function public.set_oc_code(p_code text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_boss() then raise exception 'not_allowed'; end if;
  if length(trim(coalesce(p_code, ''))) < 6 then raise exception 'too_short'; end if;
  if exists (select 1 from public.box_settings where k in ('code','owcode') and upper(v) = upper(trim(p_code))) then raise exception 'already_used'; end if;
  insert into public.box_settings (k, v) values ('occode', upper(trim(p_code))) on conflict (k) do update set v = excluded.v;
end $$;

create or replace function public.check_box_code(p_code text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.box_settings where k in ('code', 'owcode', 'occode') and upper(v) = upper(trim(p_code)))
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
  prof := (coalesce(p_profile, '{}') - 'email' - 'ow' - 'oc') || jsonb_build_object('id', uid::text, 'role', r);
  if public.is_owner_code(p_code) then prof := prof || jsonb_build_object('ow', true, 'role', 'athlete'); end if;
  if exists (select 1 from public.box_settings where k = 'occode' and upper(v) = upper(trim(p_code))) then
    prof := prof || jsonb_build_object('oc', true, 'role', 'athlete');
  end if;
  perform set_config('cfsb.rpc', '1', true);
  insert into docs (col, id, owner, data) values ('members', uid::text, uid, prof);
  return prof;
end $$;

revoke all on function public.get_oc_code(), public.set_oc_code(text) from public, anon;
grant execute on function public.get_oc_code(), public.set_oc_code(text) to authenticated;
select k from public.box_settings where k in ('code','owcode','occode');
