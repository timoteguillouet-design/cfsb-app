# Compte de démonstration pour les vérificateurs Apple / Google

Les vérificateurs ne peuvent pas recevoir le code de connexion par mail. Ce compte leur permet d'entrer avec un e-mail et un mot de passe.

- E-mail du compte : crossfitsamarobriva+review@gmail.com (arrive dans la boîte de la box)
- Rôle : adhérent simple (pas coach, pas admin)
- État actuel : **désactivé**

## Comment c'est verrouillé
1. Le bouton « Accès vérificateur (App Review) » n'apparaît sur l'écran de connexion que si `review: true` dans `config.js`.
2. Même avec le bon mot de passe, le compte ne voit rien tant qu'il n'a pas de fiche membre : la base refuse tout accès aux comptes sans fiche. Désactiver = supprimer sa fiche.

## Mise en place (une seule fois, par Timoté)
Supabase › Authentication › Users › Add user › Create new user :
- Email : crossfitsamarobriva+review@gmail.com
- Password : un mot de passe solide, à noter (il sera donné aux vérificateurs)
- Cocher « Auto Confirm User »

Tant que l'étape « Activer » n'est pas faite, ce compte ne sert à rien.

## Activer (le jour de l'envoi en validation)
1. Dans Supabase › SQL Editor :

```sql
insert into public.docs (col, id, owner, data)
select 'members', u.id::text, u.id, jsonb_build_object(
  'prenom','Démo','nom','App Review','role','athlete','sexe','H',
  'naiss','1990-01-01','joined', to_char(now(),'YYYY-MM-DD'),
  'goal', 3, 'obj','Rester en forme et en bonne santé','prPublic', false)
from auth.users u where u.email = 'crossfitsamarobriva+review@gmail.com'
on conflict do nothing;
```

2. Dans `config.js`, passer `review: false` à `review: true`, puis redéployer.
3. Dans le formulaire des stores, donner l'e-mail et le mot de passe, avec la note : « Sur l'écran de connexion, ouvrir “Accès vérificateur (App Review)”. »

## Désactiver (une fois l'appli validée)
1. Dans Supabase › SQL Editor :

```sql
delete from public.docs
where owner = (select id from auth.users where email = 'crossfitsamarobriva+review@gmail.com')
   or (col = 'members' and id = (select id::text from auth.users where email = 'crossfitsamarobriva+review@gmail.com'));
```

2. Remettre `review: false` dans `config.js` et redéployer.
