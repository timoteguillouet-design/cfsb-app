-- =====================================================================
-- CFSB · Essai mobilité (janvier 2027)
--   • mobPaid (accès payé jusqu'au AAAA-MM-JJ, ou 'vie') : seul un admin peut le changer
--   • mobTrial (début des 7 jours offerts) : posé une seule fois par l'appli, l'adhérent ne peut pas le repousser
--   • Chaque lundi à 8 h : mail à la box avec les personnes à relancer par SMS
-- =====================================================================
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
      foreach k in array array['role', 'off', 'offAt', 'cfsbOk', 'mobPaid', 'mobPlan', 'mobSince'] loop
        if old.data ? k then new.data := jsonb_set(new.data, array[k], old.data->k);
        else new.data := new.data - k; end if;
      end loop;
      if old.data ? 'mobTrial' then new.data := jsonb_set(new.data, '{mobTrial}', old.data->'mobTrial'); end if;
    end if;
    if new.col = 'chal' and auth.uid() is not null and not public.is_prog() then
      if old.data ? 'coach' then new.data := jsonb_set(new.data, '{coach}', old.data->'coach');
      else new.data := new.data - 'coach'; end if;
    end if;
  elsif new.col = 'members' and not public.is_admin() and not rpc then
    new.data := new.data - 'off' - 'offAt' - 'cfsbOk' - 'mobPaid' - 'mobPlan' - 'mobSince';
  end if;
  if new.col = 'members' then
    new.data := new.data - 'email';               -- jamais d'email visible des autres membres
  end if;
  return new;
end $$;

-- Mail du lundi : essais en cours, essais terminés à relancer, abonnements qui se terminent
create or replace function public.mob_trial_digest() returns void
language plpgsql security definer set search_path = public as $$
declare
  t date := (now() at time zone 'Europe/Paris')::date;
  cfg jsonb; page text; lm text; la text; lv text;
  enc text; fin text; abo text; sms text; n int := 0;
begin
  select data into cfg from public.docs where col = 'cfg' and id = 'mobpay';
  page := coalesce(cfg->>'page', 'https://app.crossfit-samarobriva.fr/mobilite');
  lm := coalesce(cfg->>'m', '(lien mensuel à créer)');
  la := coalesce(cfg->>'a', '(lien annuel à créer)');
  lv := coalesce(cfg->>'v', '(lien à vie à créer)');

  with m as (
    select data->>'prenom' p, data->>'nom' nm, coalesce(nullif(data->>'tel', ''), 'pas de téléphone') tel,
           (data->>'mobTrial')::date + 7 f, data->>'mobPaid' paid, data->>'role' r
      from public.docs where col = 'members' and coalesce(data->>'off', '') = '' and coalesce(data->>'oc', '') in ('', 'false') )
  select
    string_agg(case when f > t and coalesce(paid, '') = '' then format('• %s %s · %s · fin le %s', p, nm, tel, to_char(f, 'DD/MM')) end, E'\n' order by f),
    string_agg(case when f <= t and f > t - 35 and (paid is null or (paid <> 'vie' and paid::date < t)) then format('• %s %s · %s · terminé le %s', p, nm, tel, to_char(f, 'DD/MM')) end, E'\n' order by f desc),
    string_agg(case when paid is not null and paid <> 'vie' and paid::date >= t and paid::date < t + 8 then format('• %s %s · %s · payé jusqu''au %s', p, nm, tel, to_char(paid::date, 'DD/MM')) end, E'\n' order by paid),
    count(*) filter (where f > t - 35 and coalesce(r, '') not in ('coach', 'admin'))
  into enc, fin, abo, n
  from m where f is not null or paid is not null;

  if coalesce(n, 0) = 0 and abo is null then return; end if;

  sms := 'Salut [prénom] ! Tes 7 jours offerts sur la mobilité de l''appli CFSB sont terminés. '
      || 'Pour continuer à travailler tes points faibles avec toutes les séances et les programmes, c''est par ici : '
      || page || E'\nÀ bientôt à la box ! Timoté';

  insert into public.docs (col, id, owner, data) values ('mail', 'mobessai' || extract(epoch from now())::bigint, null,
    jsonb_build_object('subject', '[App CFSB] Mobilité : personnes à relancer cette semaine',
      'body',
      'ESSAIS TERMINÉS, À RELANCER PAR SMS' || E'\n' || coalesce(fin, 'Personne cette semaine.') || E'\n\n' ||
      'ESSAIS EN COURS (à relancer le jour de la fin)' || E'\n' || coalesce(enc, 'Personne.') || E'\n\n' ||
      'ABONNEMENTS QUI SE TERMINENT DANS LES 7 JOURS' || E'\n' || coalesce(abo, 'Aucun.') || E'\n\n' ||
      '— SMS À ENVOYER (remplace [prénom]) —' || E'\n' || sms || E'\n\n' ||
      '— LIENS —' || E'\n' ||
      'Page de présentation : ' || page || E'\n' ||
      'Paiement mensuel (7,99 €/mois) : ' || lm || E'\n' ||
      'Paiement annuel (79 €/an) : ' || la || E'\n' ||
      'Paiement à vie (169 €) : ' || lv || E'\n\n' ||
      'Après le paiement : dans l''appli, ouvre la fiche de la personne › Accès programmes mobilité › +1 mois, +1 an ou À vie.'));
end $$;
revoke execute on function public.mob_trial_digest() from public, anon, authenticated;
select cron.unschedule(jobid) from cron.job where jobname = 'cfsb-mob-essai';
select cron.schedule('cfsb-mob-essai', '0 7 * * 1', $$select public.mob_trial_digest()$$);  -- 8 h l'hiver, 9 h l'été (UTC)

-- Liens (page + Stripe CrossFit Samarobriva), lus par le mail du lundi
insert into public.docs (col, id, owner, data) values ('cfg', 'mobpay', null, jsonb_build_object(
  'page', 'https://app.crossfit-samarobriva.fr/mobilite',
  'm', 'https://buy.stripe.com/cNi9ATe1GcPRgacgMLgIo0r',
  'a', 'https://buy.stripe.com/28E28rbTy9DF2jm9kjgIo0s',
  'v', 'https://buy.stripe.com/eVq5kDaPu8zB6zC0NNgIo0t'))
on conflict (col, id) do update set data = excluded.data;
