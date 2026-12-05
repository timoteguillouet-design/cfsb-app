# CFSB · CrossFit Samarobriva

Appli de la box : WOD du jour, scores, classement, PR, commentaires, événements et outils.

- Site statique (aucune compilation) : `index.html` à la racine, hébergé sur Vercel.
- Données : Supabase (région Europe). Le schéma et les règles de sécurité sont dans `supabase/schema.sql`.
- `config.js` contient l'URL du projet et la clé **publique** Supabase (faite pour être visible).
