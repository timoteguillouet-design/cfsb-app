-- Écran TV / bouton « Relire le document » (Timoté, 23/12/2026)
-- Donne à la tâche planifiée la dernière demande de relecture (dates seulement), sans connexion.
-- À coller dans Supabase > SQL Editor > Run.
create or replace function public.prog_request()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id',   data->'v'->>'id',
    'from', data->'v'->>'from',
    'to',   data->'v'->>'to',
    'at',   data->'v'->>'at',
    'done', coalesce((data->'v'->>'done')::boolean, false))
  from public.docs where col = 'cfg' and id = 'preq'
$$;
revoke all on function public.prog_request() from public;
grant execute on function public.prog_request() to anon, authenticated;
