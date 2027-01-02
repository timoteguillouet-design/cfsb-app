# Programmation automatique CFSB

Source : Google Doc « PROGRA BOX » (id 1PeR7pes12crdN-O0X-VYJWL9_-_Q04cOrYq1YQkdMTM), lu avec le connecteur Google Drive (read_file_content).

## Règles (données par Timoté)
- Les séances sont prises **dans l’ordre du document**, semaine par semaine (une semaine = un bloc « du X au Y » ou les séances qui suivent jusqu’au lundi suivant). Les intitulés de jour du doc peuvent être faux : la 1re séance de la semaine = lundi, la 2e = mardi, la 3e = mercredi… Les jours se suivent de façon calendaire.
- **Jamais de séance le dimanche** (la 7e séance d’une semaine est ignorée). Le dimanche, l’appli affiche une carte « Rest Day ».
- **Jours de fermeture de la box : jamais de WOD** (null), même si le doc en contient une : 31 décembre 2026 et 1er janvier 2027 (le 2 janvier est finalement ouvert, Timoté 18/12). Semaine du 21/12 : Turkish Get-up le samedi 26 (pas de WOD le jeudi 24), demande de Timoté 18/12. Les séances ne sont pas décalées. L’appli affiche une carte de fête ces jours-là (Noël 25-26/12, nouvel an 31/12 et 1/1).
- Un jour sans séance dans le doc = pas de WOD (`null` dans prog.json).
- Si un tableau récapitulatif et une séance détaillée se contredisent, la séance détaillée fait foi. Une séance qui n’existe que dans le récapitulatif est quand même programmée à son rang.
- **Uniquement les WODs** : jamais de stimulus, versions, échauffement, skills, logistique, focus, notes de coaching ni accessoires. Seule la partie « WOD » est saisie (workout complet, charges F/H au format 29/43 kg, cap, ligne « Score : … »). S’il y a plusieurs WODs dans la journée, mettre plusieurs workouts (le 2e et suivants dans `more`) ; s’il n’y en a qu’un, un seul.
- Un workout par score : un 2e score (reps, 1RM…) va dans `more`. Les tests de charge sont reliés aux records avec `link: {k:'lift', mv:'<nom exact de MOVES>', r:<reps>}`.
- Types de score : time, rounds, reps, load, cal, meters, other, check, none. Formats : fortime, amrap, emom, strength, max, tabata, "".
- AMRAP (règle de Timoté, 15/12) : AMRAP en tours (plusieurs mouvements qui se répètent) → type `rounds` : l'adhérent a deux cases, rounds et reps. AMRAP sans tours (un seul mouvement, ou total de reps / calories) → type `reps` (ou `cal`) : une seule case.

## Fonctionnement
- `prog/make.py` génère `prog.json` (`wods` : date → workout ou null).
- L’appli (compte **admin**, à l’ouverture) lit `prog.json` et écrit les WODs dans la base pour les dates à partir d’aujourd’hui, sans toucher un jour où des scores existent déjà ni un jour déjà appliqué avec le même contenu.
- Mise à jour hebdomadaire : modifier `prog/make.py`, lancer `python3 prog/make.py`, puis commit + push de `prog/make.py` et `prog.json` uniquement. **Ne jamais toucher à index.html** dans cette tâche (et ne jamais publier la version démo).

## Images de la programmation complète (coachs)
- Le 12/12, Timoté a demandé que les coachs voient, dans l'espace coach (calendrier), **l'image** de la séance complète du doc PROGRA BOX (warm-up, skills, WOD, focus), sans retranscription.
- `prog/img_make.py` : exporter le doc en PDF (connecteur Drive, `download_file_content` en `application/pdf`), adapter la liste `MAP` (titre de séance → date de l'appli, titres les plus précis en premier), puis `python3 prog/img_make.py <progra.pdf> progimg` depuis la racine du dépôt : il découpe chaque séance (même sur plusieurs pages) en `progimg/AAAA-MM-JJ.jpg` et complète `progimg/index.json`. La page « tableau récapitulatif » est ignorée automatiquement.
- La tâche planifiée « Programmation CFSB hebdo » (jeudi 17 h 35) fait la programmation ET les images en même temps (demande de Timoté, 12/12).
- Copier `img/*` dans `progimg/` du dépôt, commit + push. L'appli (coachs et admins) lit `progimg/index.json` et affiche l'image du jour sélectionné, agrandissable au toucher.

## Séances Cardio (depuis le 12/12)
- Source : Google Doc « CARDIO & CORE ABS PROGRAMMATION » (id 1-Nh_Gg9QyVB71Zj5-vzPB-Eby-Cr5kn0UQMzZo89tSo), non accessible par le connecteur Drive : lu via Chrome en vue `/mobilebasic`.
- 4 séances par semaine (lundi → jeudi). Uniquement la partie « SÉANCE » (jamais le warm-up), ajoutée en workout supplémentaire (`more`) du jour, titre toujours « Cardio Samarox » (demande de Timoté, pour bien le distinguer du WOD).
- Dans `prog/make.py`, dictionnaire `CARDIO`. Pour l'instant : semaine du 14 au 20 décembre uniquement (Timoté).

## WOD avec deux scores
Quand un même WOD a deux scores (ex. temps + reps), NE PAS créer de workout supplémentaire. Garder une seule carte et ajouter `P[jour]["s2"]={"t":"reps"|"cal"|"m"|"kg"|"rounds","l":"libellé"}` : l'adhérent entre le score 1 (type du WOD) et le score 2 dans le même formulaire ; chaque score a son propre classement (deux classements sous la carte). Exception : une partie vraiment séparée (ex. 1RM après repos, liée aux PR) reste un workout à part.

## Images des séances Cardio (coachs, depuis le 12/12)
- Timoté veut aussi l'image de la séance Cardio (warm-up + séance) les jours où il y en a une, **juste sous l'image PROGRA BOX** dans l'espace coach.
- Le doc Cardio n'est pas exportable en PDF : lire la vue `/mobilebasic` dans le navigateur, extraire les lignes du tableau de la semaine dans `prog/cardio_data.json` (texte, gras entre `**`), adapter `dates` et le titre dans `prog/cardio_img.py`, puis `python3 prog/cardio_img.py` depuis la racine du dépôt.
- Fichiers : `progimg/cardio-AAAA-MM-JJ.jpg`, liste dans la clé `cardio` de `progimg/index.json` (img_make.py la conserve).
- Pour l'instant : semaine du 14 au 17 décembre uniquement (Timoté).

## Démos vidéo de l'écran TV (depuis le 02/01/2027, demande de Timoté)
- À chaque import ou relecture de la programmation, après `python3 prog/make.py` : lancer `python3 prog/demos.py` depuis la racine du dépôt (prérequis : playwright + chromium).
- Le script lit les WODs à venir de `prog.json`, repère avec l'appli en ligne (`wodMoves`) les mouvements qui n'ont ni vidéo tournée chez nous ni démo CrossFit connue, cherche pour chacun une vidéo YouTube courte (`/api/ytfind`) et l'ajoute à `demos.json` (racine du dépôt). Les mouvements déjà présents ne sont pas recherchés à nouveau.
- Commit + push de `demos.json` avec `prog.json`. Dans le résumé, lister les nouveaux mouvements et le titre de la vidéo trouvée, et signaler ceux sans résultat.
- Ordre de priorité sur la TV : vidéo tournée au studio > démo CrossFit connue de l'appli > lien de `demos.json`. Les mouvements sans vidéo à nous s'ajoutent aussi tout seuls au studio « Tournage · Mouvements des WOD ».
