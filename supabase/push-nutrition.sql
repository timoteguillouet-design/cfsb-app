-- =====================================================================
-- CFSB · Notifications push du suivi nutrition
-- À coller dans Supabase > SQL Editor > Run (une seule fois).
-- Nécessite la fonction public.push_send (fichier mise-a-jour.sql).
--
-- Ajout par le membre (photos, plan / document, bilan InBody, semainier, feedback de la semaine)
--   → son coach référent + Timoté + Pierre
-- Ajout par un coach → le membre
-- =====================================================================

-- Timoté et Pierre (accès à tous les suivis nutrition)
create or replace function public.nu_heads() returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(id::uuid), '{}') from public.docs
   where col = 'members'
     and lower(coalesce(data->>'prenom', '') || ' ' || coalesce(data->>'nom', '')) ~ '(timot[eé] guillouet|pierre dubois)';
$$;
revoke execute on function public.nu_heads() from public, anon, authenticated;

create or replace function public.nu_first(p uuid) returns text
language sql stable security definer set search_path = public as $$
  select coalesce(nullif(case when data->>'useNick' = 'true' then data->>'surnom' end, ''), nullif(data->>'prenom', ''), 'Quelqu''un')
    from public.docs where col = 'members' and id = p::text;
$$;
revoke execute on function public.nu_first(uuid) from public, anon, authenticated;

-- Envoie la notification au bon public selon qui a fait l'ajout
drop function if exists public.push_nu(uuid, text, text, text);
create or replace function public.push_nu(p_member uuid, p_coach text, p_what text, p_kind text, p_body text default null) returns void
language plpgsql security definer set search_path = public as $$
declare actor uuid := auth.uid(); dest uuid[]; who text;
begin
  if p_member is null then return; end if;
  if actor = p_member then
    dest := public.nu_heads();
    if p_coach ~ '^[0-9a-f-]{36}$' then dest := array_append(dest, p_coach::uuid); end if;
    select coalesce(array_agg(distinct u), '{}') into dest from unnest(dest) u where u <> actor;
    if array_length(dest, 1) is null then return; end if;
    who := coalesce(public.nu_first(p_member), 'Un membre');
    perform public.push_send(dest, '🥗 ' || who || ' a ajouté ' || p_what,
      coalesce(p_body, 'Suivi nutrition · touche pour ouvrir son espace'), '/?nu=' || p_member, 'nu-' || p_member || '-' || p_kind);
  else
    who := case when actor is null then 'Ton coach' else coalesce(public.nu_first(actor), 'Ton coach') end;
    perform public.push_send(array[p_member], '🥗 Nouveau dans ton suivi nutrition',
      who || ' a ajouté ' || p_what, '/?nu=' || p_member, 'nu-' || p_member || '-' || p_kind);
  end if;
end $$;
revoke execute on function public.push_nu(uuid, text, text, text, text) from public, anon, authenticated;

-- Nombre d'éléments (photos, plans) dont l'id est nouveau
create or replace function public.nu_new(n jsonb, o jsonb) returns int
language sql immutable as $$
  select count(*)::int from jsonb_array_elements(case when jsonb_typeof(n) = 'array' then n else '[]' end) e
   where not exists (select 1 from jsonb_array_elements(case when jsonb_typeof(o) = 'array' then o else '[]' end) x where x->>'id' = e->>'id');
$$;

create or replace function public.push_on_nu() returns trigger
language plpgsql security definer set search_path = public as $$
declare np int; nl int; nf int; coach text; f jsonb;
begin
  if new.col = 'chal' then
    coach := coalesce(nullif(new.data->>'coach', ''), new.data->>'by');
    np := public.nu_new(new.data->'photos', case when tg_op = 'UPDATE' then old.data->'photos' end);
    nl := public.nu_new(new.data->'plans',  case when tg_op = 'UPDATE' then old.data->'plans' end);
    if np > 0 then perform public.push_nu(new.owner, coach, case when np = 1 then 'une photo' else np || ' photos' end, 'ph'); end if;
    if nl > 0 then perform public.push_nu(new.owner, coach, case when nl = 1 then 'un plan alimentaire' else nl || ' documents (plan alimentaire)' end, 'pl'); end if;
    nf := public.nu_new(new.data->'fb', case when tg_op = 'UPDATE' then old.data->'fb' end);
    if nf > 0 then
      f := new.data->'fb'->(jsonb_array_length(new.data->'fb') - 1);
      perform public.push_nu(new.owner, coach, 'son point de la semaine', 'fb',
        concat_ws(' · ',
          case when f ? 'w' then 'Poids ' || replace(f->>'w', '.', ',') || ' kg' end,
          case f->>'plan' when 'oui' then 'Plan suivi' when 'moitie' then 'Plan suivi à moitié' when 'moitié' then 'Plan suivi à moitié' when 'non' then 'Plan pas suivi' end,
          nullif(left(coalesce(f->>'txt', ''), 90), '')));
    end if;
  elsif new.col = 'inbody' and tg_op = 'INSERT' then
    select coalesce(nullif(c.data->>'coach', ''), c.data->>'by') into coach
      from public.docs c where c.col = 'chal' and c.owner = new.owner limit 1;
    perform public.push_nu(new.owner, coach, 'un bilan InBody', 'ib');
  elsif new.col = 'sems' and (tg_op = 'INSERT' or coalesce(new.data->>'at', '') <> coalesce(old.data->>'at', '')) then
    select coalesce(nullif(c.data->>'coach', ''), c.data->>'by') into coach
      from public.docs c where c.col = 'chal' and c.owner = new.owner limit 1;
    perform public.push_nu(new.owner, coach, 'son semainier', 'sem');
  end if;
  return new;
exception when others then
  return new;   -- une notification ratée ne doit jamais bloquer l'enregistrement
end $$;

drop trigger if exists docs_push_nu on public.docs;
create trigger docs_push_nu after insert or update on public.docs
for each row when (new.col in ('chal', 'inbody', 'sems')) execute function public.push_on_nu();
