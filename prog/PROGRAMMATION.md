# Programmation automatique CFSB

Source : Google Doc « PROGRA BOX » (id 1PeR7pes12crdN-O0X-VYJWL9_-_Q04cOrYq1YQkdMTM), lu avec le connecteur Google Drive (read_file_content).

## Règles (données par Timoté)
- Les séances sont prises **dans l’ordre du document**, semaine par semaine (une semaine = un bloc « du X au Y » ou les séances qui suivent jusqu’au lundi suivant). Les intitulés de jour du doc peuvent être faux : la 1re séance de la semaine = lundi, la 2e = mardi, la 3e = mercredi… Les jours se suivent de façon calendaire.
- **Jamais de séance le dimanche** (la 7e séance d’une semaine est ignorée). Le dimanche, l’appli affiche une carte « Rest Day ».
- Un jour sans séance dans le doc = pas de WOD (`null` dans prog.json).
- Si un tableau récapitulatif et une séance détaillée se contredisent, la séance détaillée fait foi. Une séance qui n’existe que dans le récapitulatif est quand même programmée à son rang.
- Les adhérents ne voient que la partie « WOD » : y mettre le workout complet, les charges F/H (format 29/43 kg), le cap et la ligne « Score : … ». Stimulus, versions, échauffement/skills/logistique et focus vont dans les autres parties (visibles des coachs).
- Un workout par score : un 2e score (reps, 1RM…) va dans `more`. Les tests de charge sont reliés aux records avec `link: {k:'lift', mv:'<nom exact de MOVES>', r:<reps>}`.
- Types de score : time, rounds, reps, load, cal, meters, other, check, none. Formats : fortime, amrap, emom, strength, max, tabata, "".

## Fonctionnement
- `prog/make.py` génère `prog.json` (`wods` : date → workout ou null).
- L’appli (compte **admin**, à l’ouverture) lit `prog.json` et écrit les WODs dans la base pour les dates à partir d’aujourd’hui, sans toucher un jour où des scores existent déjà ni un jour déjà appliqué avec le même contenu.
- Mise à jour hebdomadaire : modifier `prog/make.py`, lancer `python3 prog/make.py`, puis commit + push de `prog/make.py` et `prog.json` uniquement. **Ne jamais toucher à index.html** dans cette tâche (et ne jamais publier la version démo).
