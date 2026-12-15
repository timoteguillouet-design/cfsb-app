-- CFSB · Score d'équipe : le capitaine (celui qui a entré le score) corrige aussi la copie de ses partenaires,
-- sauf si un partenaire a déjà modifié son score lui-même (sa valeur n'est plus celle d'origine).
create or replace function public.team_update(p_date text, p_w int, p_old text, p_val text, p_div text, p_am jsonb)
returns int language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); n int := 0; myname text; touched uuid[] := '{}'; r record;
begin
  if me is null or not public.is_member() then raise exception 'not_member'; end if;
  if p_date !~ '^\d{4}-\d{2}-\d{2}$' or coalesce(p_val,'') = '' then raise exception 'bad_input'; end if;
  select coalesce(data->>'prenom','') into myname from docs where col='members' and id=me::text;
  for r in select id, owner from docs
     where col='scores' and data->>'by' = me::text and data->>'date' = p_date
       and coalesce(nullif(data->>'w',''),'0')::int = p_w
       and data->>'val' = p_old
  loop
    update docs set data = case when p_am is null or jsonb_typeof(p_am) <> 'array'
                                then (data - 'am') || jsonb_build_object('val', p_val, 'div', coalesce(p_div,'rx'))
                                else data || jsonb_build_object('val', p_val, 'div', coalesce(p_div,'rx'), 'am', p_am) end
     where col='scores' and id=r.id;
    n := n + 1; touched := touched || r.owner;
  end loop;
  if n > 0 and p_old <> p_val then
    begin
      perform public.push_send(touched, 'Score d’équipe corrigé', myname||' a corrigé votre score : '||p_val||'.', '/?d='||p_date, 'team'||p_date, null);
    exception when others then null; end;
  end if;
  return n;
end $$;
revoke execute on function public.team_update(text,int,text,text,text,jsonb) from public, anon;
grant execute on function public.team_update(text,int,text,text,text,jsonb) to authenticated;
select 'ok' as team_update;
