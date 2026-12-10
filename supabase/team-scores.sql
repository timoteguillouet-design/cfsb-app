-- CFSB · Score en binôme / trinôme : le score est ajouté aux partenaires (modifiable ensuite par chacun)
create or replace function public.team_scores(p_date text, p_w int, p_val text, p_div text, p_uids uuid[])
returns int language plpgsql security definer set search_path = public as $$
declare sid text; u uuid; n int := 0; m jsonb; me uuid := auth.uid(); team jsonb; myname text; added uuid[] := '{}';
begin
  if me is null or not public.is_member() then raise exception 'not_member'; end if;
  if p_date !~ '^\d{4}-\d{2}-\d{2}$' or coalesce(p_val,'') = '' then raise exception 'bad_input'; end if;
  if coalesce(array_length(p_uids,1),0) > 2 then raise exception 'too_many'; end if;
  team := to_jsonb(array_prepend(me::text, array(select x::text from unnest(p_uids) x)));
  select coalesce(data->>'prenom','') into myname from docs where col='members' and id=me::text;
  foreach u in array p_uids loop
    if u = me then continue; end if;
    select data into m from docs where col='members' and id=u::text;
    if m is null then continue; end if;
    if exists (select 1 from docs where col='scores' and owner=u and data->>'date'=p_date
               and coalesce(nullif(data->>'w',''),'0')::int = p_w) then continue; end if;
    sid := 's'||(extract(epoch from clock_timestamp())*1000)::bigint||substr(md5(u::text),1,4);
    insert into docs(col,id,owner,data) values ('scores', sid, u,
      jsonb_strip_nulls(jsonb_build_object('id', sid,
        'uid',u::text,'date',p_date,'name',coalesce(m->>'prenom',''),'val',p_val,'div',coalesce(p_div,'rx'),
        'sex',coalesce(m->>'sexe','H'),'note','','bumps','[]'::jsonb,'com','[]'::jsonb,'team',team,'by',me::text,
        'w', case when p_w > 0 then to_jsonb(p_w) else null end)));
    n := n + 1; added := added || u;
  end loop;
  if n > 0 then
    begin
      perform public.push_send(added, 'Score d’équipe', myname||' a entré votre score : '||p_val||'. Tu peux le modifier si besoin.', '/?d='||p_date, 'team'||p_date, null);
    exception when others then null; end;
  end if;
  return n;
end $$;
revoke execute on function public.team_scores(text,int,text,text,uuid[]) from public, anon;
grant execute on function public.team_scores(text,int,text,text,uuid[]) to authenticated;
select 'ok' as team_scores;
