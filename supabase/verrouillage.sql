-- =====================================================================
-- CFSB · Verrouillage des droits dans la base (décembre 2026)
-- À coller dans Supabase > SQL Editor > Run (une seule fois).
--   • Programmation des WOD : Timoté et Pierre uniquement
--   • Événements et partenaires : admins uniquement
--   • Suppression d'un membre : Timoté (ou le membre lui-même)
--   • Suivi nutrition (challenge, InBody, semainier, photos) :
--       le membre, son coach référent, Timoté et Pierre
--     changer le coach référent : Timoté et Pierre ; supprimer un espace : Timoté
--   • Un membre ne peut pas modifier son rôle, son statut d'abonnement
--     (résilié) ni la validation de son ancienneté
-- =====================================================================

-- Qui est qui (identifiants de compte, pas les noms : un nom se modifie)
create or replace function public.is_boss() returns boolean
language sql stable as $$
  select auth.uid() = '712376d4-94cb-444d-a9d9-a5d8e0d3c0c3'::uuid            -- Timoté
$$;
create or replace function public.is_prog() returns boolean
language sql stable as $$
  select auth.uid() in ('712376d4-94cb-444d-a9d9-a5d8e0d3c0c3'::uuid,         -- Timoté
                        '442d8d54-b5b3-41e7-b901-23f95d5c0a10'::uuid)         -- Pierre
$$;

-- Accès au suivi nutrition d'un membre
create or replace function public.nu_can(p_member uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select p_member = auth.uid() or public.is_prog() or exists (
    select 1 from public.docs c
     where c.col = 'chal' and c.owner = p_member
       and coalesce(nullif(c.data->>'coach', ''), c.data->>'by') = auth.uid()::text)
$$;

create or replace function public.col_kind(c text) returns text
language sql immutable as $$
  select case
    when c = 'members' then 'members'
    when c = 'wods' then 'prog'
    when c in ('events','partners') then 'admin'
    when c = 'cfg' then 'staff'
    when c in ('chal','inbody','sems') then 'nutri'
    when c in ('logs','inj','mail','errs') then 'private'
    when c in ('push') then 'self'
    when c in ('scores','seeks','prs','bw','notifs') then 'own'
    else 'none' end
$$;

drop policy if exists docs_read   on public.docs;
drop policy if exists docs_insert on public.docs;
drop policy if exists docs_update on public.docs;
drop policy if exists docs_delete on public.docs;

create policy docs_read on public.docs for select to authenticated using (
  public.is_member() and (
    public.col_kind(col) in ('members','staff','own','prog','admin')
    or (public.col_kind(col) = 'private' and (owner = auth.uid() or public.is_staff()))
    or (public.col_kind(col) = 'nutri' and public.nu_can(owner))
    or (public.col_kind(col) = 'self' and owner = auth.uid())
  )
);
create policy docs_insert on public.docs for insert to authenticated with check (
  public.is_member() and (
    (public.col_kind(col) = 'staff' and public.is_staff())
    or (public.col_kind(col) = 'prog' and public.is_prog())
    or (public.col_kind(col) = 'admin' and public.is_admin())
    or (public.col_kind(col) in ('own','private') and (owner = auth.uid() or public.is_staff()))
    or (public.col_kind(col) = 'nutri' and (public.nu_can(owner) or (col = 'chal' and public.is_staff())))
    or (public.col_kind(col) = 'self' and owner = auth.uid())
  )
);
create policy docs_update on public.docs for update to authenticated
using (
  public.is_member() and (
    (public.col_kind(col) = 'members' and (id = auth.uid()::text or public.is_admin()))
    or (public.col_kind(col) = 'staff' and public.is_staff())
    or (public.col_kind(col) = 'prog' and public.is_prog())
    or (public.col_kind(col) = 'admin' and public.is_admin())
    or (public.col_kind(col) in ('own','private') and (owner = auth.uid() or public.is_staff()))
    or (public.col_kind(col) = 'nutri' and public.nu_can(owner))
    or (public.col_kind(col) = 'self' and owner = auth.uid())
  )
)
with check (
  public.col_kind(col) <> 'members' or id = auth.uid()::text or public.is_admin()
);
create policy docs_delete on public.docs for delete to authenticated using (
  public.is_member() and (
    (public.col_kind(col) = 'staff' and public.is_staff())
    or (public.col_kind(col) = 'prog' and public.is_prog())
    or (public.col_kind(col) = 'admin' and public.is_admin())
    or (public.col_kind(col) in ('own','private') and (owner = auth.uid() or public.is_staff()))
    or (col = 'chal' and public.is_boss())
    or (col in ('inbody','sems') and public.nu_can(owner))
    or (public.col_kind(col) = 'self' and owner = auth.uid())
  )
);

-- Photos et PDF du suivi nutrition (dossier = identifiant du membre)
drop policy if exists inbody_read on storage.objects;
create policy inbody_read on storage.objects for select to authenticated using (
  bucket_id = 'inbody' and public.nu_can(((storage.foldername(name))[1])::uuid)
);
drop policy if exists inbody_write on storage.objects;
create policy inbody_write on storage.objects for insert to authenticated with check (
  bucket_id = 'inbody' and public.is_staff() and public.nu_can(((storage.foldername(name))[1])::uuid)
);
drop policy if exists inbody_delete on storage.objects;
create policy inbody_delete on storage.objects for delete to authenticated using (
  bucket_id = 'inbody' and public.nu_can(((storage.foldername(name))[1])::uuid)
);

-- Garde-fous : champs que seul un admin peut changer, coach référent réservé à Timoté et Pierre
create or replace function public.docs_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare rpc boolean := coalesce(current_setting('cfsb.rpc', true), '') = '1'; k text;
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
      foreach k in array array['role', 'off', 'offAt', 'cfsbOk'] loop
        if old.data ? k then new.data := jsonb_set(new.data, array[k], old.data->k);
        else new.data := new.data - k; end if;
      end loop;
    end if;
    if new.col = 'chal' and auth.uid() is not null and not public.is_prog() then
      if old.data ? 'coach' then new.data := jsonb_set(new.data, '{coach}', old.data->'coach');
      else new.data := new.data - 'coach'; end if;
    end if;
  elsif new.col = 'members' and not public.is_admin() and not rpc then
    new.data := new.data - 'off' - 'offAt' - 'cfsbOk';
  end if;
  if new.col = 'members' then
    new.data := new.data - 'email';               -- jamais d'email visible des autres membres
  end if;
  return new;
end $$;

-- Supprimer un compte : soi-même, ou n'importe quel membre pour Timoté
create or replace function public.delete_member(p_uid text) returns void
language plpgsql security definer set search_path = public, auth as $$
declare u uuid := p_uid::uuid;
begin
  if not (u = auth.uid() or public.is_boss()) then raise exception 'forbidden'; end if;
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
