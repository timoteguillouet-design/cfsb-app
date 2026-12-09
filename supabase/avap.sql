-- =====================================================================
-- CFSB · Défi des 10 ans « Avant CFSB / Maintenant »
-- À coller dans Supabase > SQL Editor > Run (après verrouillage.sql).
--   • Collection 'avap' : chaque membre publie sa participation, tous les membres la voient
--   • Photos dans un compartiment privé 'avap' (lecture : membres connectés ; écriture : dans son propre dossier)
--   • Notification aux coachs à chaque nouvelle participation
-- =====================================================================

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
    when c in ('scores','seeks','prs','bw','notifs','avap') then 'own'
    else 'none' end
$$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avap', 'avap', false, 5242880, array['image/jpeg'])
on conflict (id) do update set file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists avap_read on storage.objects;
create policy avap_read on storage.objects for select to authenticated using (
  bucket_id = 'avap' and public.is_member()
);
drop policy if exists avap_write on storage.objects;
create policy avap_write on storage.objects for insert to authenticated with check (
  bucket_id = 'avap' and public.is_member() and (storage.foldername(name))[1] = auth.uid()::text
);
drop policy if exists avap_update on storage.objects;
create policy avap_update on storage.objects for update to authenticated using (
  bucket_id = 'avap' and (storage.foldername(name))[1] = auth.uid()::text
);
drop policy if exists avap_delete on storage.objects;
create policy avap_delete on storage.objects for delete to authenticated using (
  bucket_id = 'avap' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_staff())
);

create or replace function public.push_on_avap() returns trigger
language plpgsql security definer set search_path = public as $$
declare staff uuid[];
begin
  select coalesce(array_agg(id::uuid), '{}') into staff from public.docs
   where col = 'members' and data->>'role' in ('coach', 'admin') and id <> new.owner::text;
  if array_length(staff, 1) is not null then
    perform public.push_send(staff, '📸 Nouvelle participation au défi des 10 ans',
      coalesce(public.nu_first(new.owner), 'Un membre') || ' a publié son Avant CFSB / Maintenant', '/?t=avap', 'avap-' || new.id);
  end if;
  return new;
exception when others then
  return new;
end $$;

drop trigger if exists docs_push_avap on public.docs;
create trigger docs_push_avap after insert on public.docs
for each row when (new.col = 'avap') execute function public.push_on_avap();
