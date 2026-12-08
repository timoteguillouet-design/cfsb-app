-- =====================================================================
-- CFSB · MISE À JOUR COMPLÈTE (à lancer une seule fois)
--   1. Envoi réel des mails (parrainage, « Écrire à la box »)
--   2. Semainiers, challenge nutrition, bilans InBody (PDF + photos)
--   3. Notifications push (commentaires sur ton score, nouveaux événements)
--   4. Sauvegarde automatique chaque semaine
--   5. Suivi des bugs (rapport par mail chaque soir s'il y en a eu)
-- À coller dans Supabase > SQL Editor > New query > Run
-- Avant : créer les 2 secrets du coffre (voir le guide) :
--   select vault.create_secret('TA_CLE_BREVO', 'brevo_api');
--   select vault.create_secret('LE_SECRET_PUSH', 'push_secret');
-- =====================================================================
create extension if not exists pg_net with schema extensions;

-- Les messages sont rangés dans la collection « mail » :
-- l'adhérent qui l'envoie et les coachs peuvent le lire, personne d'autre.
create or replace function public.col_kind(c text) returns text
language sql immutable as $$
  select case
    when c = 'members' then 'members'
    when c in ('wods','events','partners','cfg') then 'staff'
    when c in ('logs','inj','mail','sems','inbody','chal','errs') then 'private'
    when c in ('push') then 'self'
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
  bucket_id = 'inbody' and (public.is_staff() or (storage.foldername(name))[1] = auth.uid()::text)
);


-- =====================================================================
-- Accès : les abonnements push ne sont visibles que par leur propriétaire
-- =====================================================================
drop policy if exists docs_read   on public.docs;
drop policy if exists docs_insert on public.docs;
drop policy if exists docs_update on public.docs;
drop policy if exists docs_delete on public.docs;
create policy docs_read on public.docs for select to authenticated using (
  public.is_member() and (
    public.col_kind(col) in ('members','staff','own')
    or (public.col_kind(col) = 'private' and (owner = auth.uid() or public.is_staff()))
    or (public.col_kind(col) = 'self' and owner = auth.uid())
  )
);
create policy docs_insert on public.docs for insert to authenticated with check (
  public.is_member() and (
    (public.col_kind(col) = 'staff' and public.is_staff())
    or (public.col_kind(col) in ('own','private') and (owner = auth.uid() or public.is_staff()))
    or (public.col_kind(col) = 'self' and owner = auth.uid())
  )
);
create policy docs_update on public.docs for update to authenticated
using (
  public.is_member() and (
    (public.col_kind(col) = 'members' and (id = auth.uid()::text or public.is_admin()))
    or (public.col_kind(col) = 'staff' and public.is_staff())
    or (public.col_kind(col) in ('own','private') and (owner = auth.uid() or public.is_staff()))
    or (public.col_kind(col) = 'self' and owner = auth.uid())
  )
)
with check (
  public.col_kind(col) <> 'members' or id = auth.uid()::text or public.is_admin()
);
create policy docs_delete on public.docs for delete to authenticated using (
  public.is_member() and (
    (public.col_kind(col) = 'staff' and public.is_staff())
    or (public.col_kind(col) in ('own','private') and (owner = auth.uid() or public.is_staff()))
    or (public.col_kind(col) = 'self' and owner = auth.uid())
  )
);

-- =====================================================================
-- 3. NOTIFICATIONS PUSH
-- =====================================================================
create extension if not exists pg_cron;

create table if not exists public.push_sent (id text primary key, at timestamptz not null default now());
alter table public.push_sent enable row level security;   -- aucune policy : interne

-- Envoi à une liste de membres (null = tout le monde) via la fonction Vercel /api/push
create or replace function public.push_send(p_uids uuid[], p_title text, p_body text, p_url text, p_tag text, p_kind text default null) returns void
language plpgsql security definer set search_path = public, extensions as $$
declare s text; subs jsonb;
begin
  select decrypted_secret into s from vault.decrypted_secrets where name = 'push_secret' limit 1;
  if s is null then return; end if;
  select coalesce(jsonb_agg(jsonb_build_object('endpoint', d.data->>'endpoint', 'keys', d.data->'keys')), '[]'::jsonb) into subs
    from public.docs d
    join public.docs m on m.col = 'members' and m.id = d.owner::text
   where d.col = 'push' and d.data ? 'endpoint' and (p_uids is null or d.owner = any(p_uids))
     and (p_kind is null or coalesce(m.data->>(case p_kind when 'ev' then 'notifEv' else 'notifCm' end), 'true') <> 'false');
  if jsonb_array_length(subs) = 0 then return; end if;
  perform net.http_post(
    url     := 'https://cfsb-app-eight.vercel.app/api/push',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', s),
    body    := jsonb_build_object('subs', subs, 'title', p_title, 'body', p_body, 'url', p_url, 'tag', p_tag)
  );
end $$;

revoke execute on function public.push_send(uuid[], text, text, text, text, text) from public, anon, authenticated;

-- Événements publiés (tout de suite ou à la date de publication programmée), une seule fois chacun
create or replace function public.push_events() returns void
language plpgsql security definer set search_path = public as $$
declare e record; loc timestamp := now() at time zone 'Europe/Paris';
begin
  for e in
    select d.id, d.data from public.docs d
     where d.col = 'events' and d.data->>'pub' = 'true'
       and (coalesce(d.data->>'pubAt', '') !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}' or (d.data->>'pubAt')::timestamp <= loc)
       and (coalesce(d.data->>'offAt', '') !~ '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}' or (d.data->>'offAt')::timestamp > loc)
       and not exists (select 1 from public.push_sent p where p.id = 'ev:' || d.id)
  loop
    insert into public.push_sent (id) values ('ev:' || e.id) on conflict do nothing;
    perform public.push_send(null, '📅 Nouvel événement à la box', coalesce(e.data->>'n', 'Découvre-le dans l''appli'), '/?ev=' || e.id, 'ev-' || e.id, 'ev');
  end loop;
end $$;

revoke execute on function public.push_events() from public, anon, authenticated;

-- Ne pas renvoyer de notification pour les événements déjà en ligne avant cette mise à jour
insert into public.push_sent (id)
select 'ev:' || id from public.docs where col = 'events' and data->>'pub' = 'true'
on conflict do nothing;

-- Déclencheur : commentaire sur un score, événement publié
create or replace function public.push_on_docs() returns trigger
language plpgsql security definer set search_path = public as $$
declare n int; o int; i int; c jsonb;
begin
  if new.col = 'scores' and tg_op = 'UPDATE' then
    n := coalesce(jsonb_array_length(new.data->'com'), 0);
    o := coalesce(jsonb_array_length(old.data->'com'), 0);
    if n > o and new.owner is not null then
      -- une notification par nouveau commentaire (même plusieurs de la même personne)
      for i in o .. n - 1 loop
        c := new.data->'com'->i;
        if coalesce(c->>'u', '') <> new.owner::text then
          perform public.push_send(array[new.owner],
            '💬 ' || coalesce(nullif(c->>'n', ''), 'Quelqu''un') || ' a commenté ton score',
            left(coalesce(c->>'t', ''), 140), '/?d=' || coalesce(new.data->>'date', ''), 'com-' || new.id || '-' || coalesce(c->>'id', i::text), 'cm');
        end if;
      end loop;
    end if;
  elsif new.col = 'events' then
    perform public.push_events();
  end if;
  return new;
end $$;
drop trigger if exists docs_push on public.docs;
create trigger docs_push after insert or update on public.docs
for each row when (new.col in ('scores', 'events')) execute function public.push_on_docs();

-- Toutes les 10 minutes : événements dont la date de publication est arrivée
select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-push-events';
select cron.schedule('cfsb-push-events', '*/10 * * * *', $$select public.push_events()$$);

-- =====================================================================
-- 4. SAUVEGARDE AUTOMATIQUE (chaque lundi à 4 h, 16 semaines gardées)
-- =====================================================================
create table if not exists public.backups (
  id bigserial primary key, at timestamptz not null default now(), n int, data jsonb
);
alter table public.backups enable row level security;   -- aucune policy : lisible via les fonctions admin ci-dessous

create or replace function public.backup_docs() returns void
language sql security definer set search_path = public as $$
  insert into public.backups (n, data)
  select count(*), coalesce(jsonb_agg(jsonb_build_object('col', col, 'id', id, 'owner', owner, 'data', data, 'updated_at', updated_at)), '[]'::jsonb)
    from public.docs where col not in ('push', 'errs', 'mail');
  delete from public.backups where at < now() - interval '16 weeks';
$$;
revoke execute on function public.backup_docs() from public, anon, authenticated;

create or replace function public.admin_backups() returns table (id bigint, at timestamptz, n int)
language sql stable security definer set search_path = public as $$
  select b.id, b.at, b.n from public.backups b where public.is_admin() order by b.at desc
$$;
create or replace function public.admin_backup(p_id bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select b.data from public.backups b where b.id = p_id and public.is_admin()
$$;
create or replace function public.admin_backup_now() returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'admin only'; end if;
  perform public.backup_docs();
end $$;
grant execute on function public.admin_backups(), public.admin_backup(bigint), public.admin_backup_now() to authenticated;

select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-backup';
select cron.schedule('cfsb-backup', '0 3 * * 1', $$select public.backup_docs()$$);
select public.backup_docs();   -- première sauvegarde tout de suite

-- =====================================================================
-- 5. SUIVI DES BUGS : rapport par mail le soir s'il y en a eu, ménage après 30 jours
-- =====================================================================
create or replace function public.errs_digest() returns void
language plpgsql security definer set search_path = public as $$
declare n int; txt text;
begin
  select count(*) into n from public.docs where col = 'errs' and updated_at > now() - interval '24 hours';
  delete from public.docs where col = 'errs' and updated_at < now() - interval '30 days';
  delete from public.docs where col = 'push' and updated_at < now() - interval '60 days';
  if n = 0 then return; end if;
  select string_agg(format('• %s × %s (%s)', c, m, v), E'\n' order by c desc) into txt from (
    select count(*) c, left(data->>'msg', 160) m, string_agg(distinct coalesce(data->>'view', '?'), ', ') v
      from public.docs where col = 'errs' and updated_at > now() - interval '24 hours'
     group by 2 order by 1 desc limit 15) t;
  insert into public.docs (col, id, owner, data) values ('mail', 'bug' || extract(epoch from now())::bigint, null,
    jsonb_build_object('subject', '[App CFSB] ' || n || ' bug(s) détecté(s) aujourd''hui',
      'body', 'Bugs rencontrés par les adhérents dans les dernières 24 h :' || E'\n\n' || txt ||
              E'\n\nDétail complet dans l''appli : Coach › Bugs détectés.'));
end $$;
revoke execute on function public.errs_digest() from public, anon, authenticated;
select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-bugs';
select cron.schedule('cfsb-bugs', '0 19 * * *', $$select public.errs_digest()$$);
