-- =====================================================================
-- CFSB · FIT4LEAD (coaching en ligne) : clients visibles par Timoté seul
-- À coller dans Supabase > SQL Editor > Run (une seule fois).
--   • Un membre marqué « oc » (client FIT4LEAD) n'est lisible que par
--     lui-même et Timoté : sa fiche, ses séances, son carnet, son suivi
--     nutrition, ses photos et bilans.
--   • Les autres membres et les autres coachs ne le voient plus, même en
--     interrogeant la base en dehors de l'appli.
--   • Politiques « restrictives » : elles s'ajoutent aux règles existantes
--     sans les remplacer (rien d'autre ne change).
-- =====================================================================

create or replace function public.oc_hidden(c text, i text, o uuid, d jsonb) returns boolean
language sql stable security definer set search_path = public as $$
  select case
    when c = 'members' then i <> coalesce(auth.uid()::text, '') and coalesce(d->>'oc', '') = 'true'
    else o is not null and o is distinct from auth.uid() and exists (
      select 1 from public.docs m
      where m.col = 'members' and m.id = o::text and coalesce(m.data->>'oc', '') = 'true')
  end
$$;

create or replace function public.is_oc(i text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.docs m
                 where m.col = 'members' and m.id = i and coalesce(m.data->>'oc', '') = 'true')
$$;

drop policy if exists docs_read_fit4lead   on public.docs;
drop policy if exists docs_update_fit4lead on public.docs;
drop policy if exists docs_delete_fit4lead on public.docs;

create policy docs_read_fit4lead on public.docs as restrictive for select to authenticated
  using (public.is_boss() or not public.oc_hidden(col, id, owner, data));
create policy docs_update_fit4lead on public.docs as restrictive for update to authenticated
  using (public.is_boss() or not public.oc_hidden(col, id, owner, data));
create policy docs_delete_fit4lead on public.docs as restrictive for delete to authenticated
  using (public.is_boss() or not public.oc_hidden(col, id, owner, data));

-- Photos et PDF du suivi nutrition d'un client FIT4LEAD (dossier = son identifiant)
drop policy if exists inbody_read_fit4lead on storage.objects;
create policy inbody_read_fit4lead on storage.objects as restrictive for select to authenticated
  using (
    bucket_id <> 'inbody' or public.is_boss()
    or (storage.foldername(name))[1] = auth.uid()::text
    or not public.is_oc((storage.foldername(name))[1])
  );

-- Vérification : doit renvoyer 4 lignes
select policyname from pg_policies where policyname like '%fit4lead%';
