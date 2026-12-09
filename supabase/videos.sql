-- Vidéos de progression (suivi nutrition) : stockage des vidéos + notification push à l'athlète
-- À lancer une fois dans Supabase > SQL Editor. Sans risque : ne supprime aucune donnée.

update storage.buckets
   set file_size_limit = 52428800,
       allowed_mime_types = array['application/pdf','image/jpeg','video/mp4','video/webm']
 where id = 'inbody';

create or replace function public.push_on_nu() returns trigger
language plpgsql security definer set search_path = public as $$
declare np int; nl int; nf int; coach text; f jsonb; nn jsonb; nv int;
begin
  if new.col = 'chal' then
    coach := coalesce(nullif(new.data->>'coach', ''), new.data->>'by');
    np := public.nu_new(new.data->'photos', case when tg_op = 'UPDATE' then old.data->'photos' end);
    nl := public.nu_new(new.data->'plans',  case when tg_op = 'UPDATE' then old.data->'plans' end);
    if np > 0 then perform public.push_nu(new.owner, coach, case when np = 1 then 'une photo' else np || ' photos' end, 'ph'); end if;
    if nl > 0 then perform public.push_nu(new.owner, coach, case when nl = 1 then 'un plan alimentaire' else nl || ' documents (plan alimentaire)' end, 'pl'); end if;
    -- Conseil du coach ajouté à un rendez-vous → le membre
    for nn in select e from jsonb_array_elements(case when jsonb_typeof(new.data->'notes') = 'array' then new.data->'notes' else '[]' end) e
       where coalesce(e->>'by', '') <> new.owner::text
         and not exists (select 1 from jsonb_array_elements(case when tg_op = 'UPDATE' and jsonb_typeof(old.data->'notes') = 'array' then old.data->'notes' else '[]' end) x where x->>'id' = e->>'id')
    loop
      perform public.push_send(array[new.owner], '💬 Conseil de ' || coalesce(public.nu_first(nullif(nn->>'by', '')::uuid), 'ton coach'),
        left(coalesce(nn->>'txt', ''), 160), '/?nu=' || new.owner, 'nu-' || new.owner || '-note');
    end loop;
    -- Nouvelle vidéo de progression publiée par le coach → l'athlète
    nv := public.nu_new(new.data->'vids', case when tg_op = 'UPDATE' then old.data->'vids' end);
    if nv > 0 then
      perform public.push_send(array[new.owner], '🎬 Ta vidéo de progression est prête',
        coalesce(public.nu_first(nullif(coach, '')::uuid), 'Ton coach') || ' vient de publier ta vidéo dans ton suivi nutrition. Regarde-la et partage-la !',
        '/?nu=' || new.owner, 'nu-' || new.owner || '-vid');
    end if;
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

select 'ok' as videos;
