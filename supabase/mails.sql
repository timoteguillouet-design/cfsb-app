-- =====================================================================
-- CFSB · mise à jour : envoi réel des mails (parrainage, « Écrire à la box »)
--        + enregistrement des semainiers (visibles par l'adhérent et les coachs)
-- À coller dans Supabase > SQL Editor > Run
-- =====================================================================
create extension if not exists pg_net with schema extensions;

-- Les messages sont rangés dans la collection « mail » :
-- l'adhérent qui l'envoie et les coachs peuvent le lire, personne d'autre.
create or replace function public.col_kind(c text) returns text
language sql immutable as $$
  select case
    when c = 'members' then 'members'
    when c in ('wods','events','partners','cfg') then 'staff'
    when c in ('logs','inj','mail','sems','inbody','chal') then 'private'
    when c in ('scores','seeks','prs','bw','notifs') then 'own'
    else 'none' end
$$;

-- À chaque nouveau message : envoi du mail à la box via Brevo
create or replace function public.send_box_mail() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare k text;
begin
  if new.col <> 'mail' then return new; end if;
  select decrypted_secret into k from vault.decrypted_secrets where name = 'brevo_api' limit 1;
  if k is null then return new; end if;
  perform net.http_post(
    url     := 'https://api.brevo.com/v3/smtp/email',
    headers := jsonb_build_object('api-key', k, 'Content-Type', 'application/json', 'accept', 'application/json'),
    body    := jsonb_build_object(
      'sender',      jsonb_build_object('name', 'Appli CFSB', 'email', 'crossfitsamarobriva@gmail.com'),
      'to',          jsonb_build_array(jsonb_build_object('email', 'crossfitsamarobriva@gmail.com', 'name', 'CrossFit Samarobriva')),
      'replyTo',     jsonb_build_object('email', coalesce(nullif(new.data->>'replyTo', ''), 'crossfitsamarobriva@gmail.com')),
      'subject',     coalesce(new.data->>'subject', '[App CFSB] Message'),
      'textContent', coalesce(new.data->>'body', '')
    )
  );
  return new;
end $$;

drop trigger if exists docs_send_mail on public.docs;
create trigger docs_send_mail after insert on public.docs
for each row when (new.col = 'mail') execute function public.send_box_mail();


-- Bilans InBody (PDF) et photos du challenge nutrition : privés (le membre voit les siens, les coachs voient et déposent tout)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('inbody', 'inbody', false, 15728640, array['application/pdf','image/jpeg'])
on conflict (id) do update set allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists inbody_read on storage.objects;
create policy inbody_read on storage.objects for select to authenticated using (
  bucket_id = 'inbody' and (public.is_staff() or (storage.foldername(name))[1] = auth.uid()::text)
);
drop policy if exists inbody_write on storage.objects;
create policy inbody_write on storage.objects for insert to authenticated with check (
  bucket_id = 'inbody' and public.is_staff()
);
drop policy if exists inbody_delete on storage.objects;
create policy inbody_delete on storage.objects for delete to authenticated using (
  bucket_id = 'inbody' and public.is_staff()
);
