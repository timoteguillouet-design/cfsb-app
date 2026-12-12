-- Mails envoyés depuis l'appli : à la box (comme avant) ou, si l'expéditeur est admin, directement à un membre avec pièce jointe
-- (ex. export CSV de ses données avant suppression du compte). Timoté, 12/12/2026.
create or replace function public.send_box_mail() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare k text; dest jsonb; adm boolean; body jsonb; em text;
begin
  if new.col <> 'mail' then return new; end if;
  select decrypted_secret into k from vault.decrypted_secrets where name = 'brevo_api' limit 1;
  if k is null then return new; end if;
  adm := exists(select 1 from public.docs where col = 'members' and id = new.owner::text and data->>'role' = 'admin');
  em := nullif(new.data->>'to', '');
  -- tout membre peut s'envoyer SES données (à sa propre adresse de connexion uniquement)
  if coalesce((new.data->>'toSelf')::boolean, false) then
    select u.email into em from auth.users u where u.id = new.owner;
    adm := true;
  elsif adm and em is null and coalesce(new.data->>'toUid', '') <> '' then
    select u.email into em from auth.users u where u.id::text = new.data->>'toUid';
  end if;
  if adm and coalesce(em, '') ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    dest := jsonb_build_array(jsonb_build_object('email', em, 'name', coalesce(new.data->>'toName', '')));
  else
    dest := jsonb_build_array(jsonb_build_object('email', 'crossfitsamarobriva@gmail.com', 'name', 'CrossFit Samarobriva'));
  end if;
  body := jsonb_build_object(
    'sender',      jsonb_build_object('name', case when adm and (new.data ? 'to' or new.data ? 'toUid' or new.data ? 'toSelf') then 'CrossFit Samarobriva' else 'Appli CFSB' end, 'email', 'crossfitsamarobriva@gmail.com'),
    'to',          dest,
    'replyTo',     jsonb_build_object('email', coalesce(nullif(new.data->>'replyTo', ''), 'crossfitsamarobriva@gmail.com')),
    'subject',     coalesce(new.data->>'subject', '[App CFSB] Message'),
    'textContent', coalesce(new.data->>'body', '')
  );
  if adm and jsonb_typeof(new.data->'att') = 'array' then
    body := body || jsonb_build_object('attachment', new.data->'att');
  end if;
  perform net.http_post(url := 'https://api.brevo.com/v3/smtp/email',
    headers := jsonb_build_object('api-key', k, 'Content-Type', 'application/json', 'accept', 'application/json'),
    body := body);
  -- la pièce jointe ne reste pas stockée dans la base
  if new.data ? 'att' then
    update public.docs set data = (data - 'att') || jsonb_build_object('attSent', true) where col = 'mail' and id = new.id;
  end if;
  return new;
end $$;
