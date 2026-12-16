-- « J'aime » sur les commentaires : autorise le champ clk (liste de {u, c}) dans doc_patch.
-- Chaque membre ne peut ajouter/retirer que son propre « j'aime » (règle existante de doc_patch).
do $x$ declare d text; begin
  d := pg_get_functiondef('public.doc_patch(text,text,text,jsonb,jsonb)'::regprocedure);
  if position('''clk''' in d) = 0 then
    d := replace(d, 'in (''com'',''bumps'')', 'in (''com'',''bumps'',''clk'')');
    execute d;
  end if;
end $x$;
