import json
def W(title,fmt,typ,wod,stim='',vers='',coach='',focus='',cap='',link=None,more=None):
    # Règle de Timoté : uniquement le WOD (jamais de stimulus, versions, notes de coaching ni accessoires)
    wod=wod.split("\n\nAccessoire")[0]
    parts=[{"n":"WOD","t":wod}]
    w={"fmt":fmt,"title":title,"type":typ,"cap":cap,"parts":parts}
    if link:w["link"]=link
    if more:w["more"]=more
    return w
P={}
P["2026-12-14"]=W("Go Big, Baby!","fortime","time",
 "3 rounds for time\n500/450 m Row ou 900/1 000 m BikeErg\n50 air squats\n25 push presses (29/43 kg)\n\nScore : temps total",
 stim="12–14 min. Machine en moins de 2 min à chaque tour, squats en moins d’1 min 30, push presses en 50–75 s. La charge permet au moins 20 reps d’affilée. Garder le gainage et l’amplitude malgré le volume.",
 vers="RX : 3 tours · 500 m Row ou 900/1 000 m BikeErg · 50 air squats · 25 push presses (29/43 kg)\nINTER : 3 tours · 450/400 m Row ou 800/900 m BikeErg · 40 air squats · 25 push presses (25/34 kg)\nDÉB : 3 tours · 300 m Row ou 600 m BikeErg · 30 air squats · 20 push presses (15/20 kg)",
 coach="WARM UP 4–17 : 3 passages · 45 s Row / BikeErg · 5 plate squats · 5 plate presses. Mobilité : ankle rocks + Spiderman stretches. Finir par 250 m Row (ou distance Bike équivalente) et 20 air squats.\nSKILL PUSH PRESS 17–23 : strict press → dip hold → dip-drive → push press → 10 reps cyclées.\nSKILL LOADING 23–28 : 2 × 8 push presses vers la charge WOD.\nHOT LAP 28–32 : 250 m Row ou 400/500 m BikeErg · 15 air squats · 10 push presses, viser moins d’1 min 45.\nSKILL L-SIT 52–56 : 3 essais · L-sit tenu au max (tuck ou une jambe tendue selon le niveau).",
 focus="▸ Garder le buste vertical, finir les jambes avant les bras.\n▸ Stabiliser le tronc sur les trois mouvements.\n▸ Garder la même amplitude à chaque tour.")
P["2026-12-15"]=W("Jungle Juice","amrap","rounds",
 "Team of 2 · AMRAP 12\n10 hang power cleans à partager (60/90 kg, environ 80 % du max)\n0–4 min : 12 toes-to-bar synchro\n4–8 min : 10 pull-ups synchro\n8–12 min : 8 chest-to-bar (4 synchro / 4 à partager), RX+ : bar muscle-ups\n\nScore : rounds + reps de l’équipe",
 stim="Viser 7 tours et plus. Cleans lourds mais enchaînés. Gym en 1–3 séries courtes. Tour moyen de 1 min à 1 min 30. Utiliser les hanches avant les bras pour préserver la prise.",
 vers="Scaled : charge ou 8 hang power cleans · T2B 6 synchro / 6 partagés · pull-ups 5 synchro / 5 partagés · gym 10 / 8 / 6 reps · montées de genoux, jumping pull-ups, jumping C2B",
 coach="WARM UP 0–15 : 30 s jumping jacks · inchworms · Spiderman stretches · tuck jumps · Superman holds · scap pull-ups · 4 mountain climbers + 1 burpee. 40 s reverse table / down dog to prayer / poignets.\nSKILL GYM : 10 kip swings · 2 × 4 big kips · 2 × 3–5 montées de genoux ou T2B alternés · 2 × 3–5 T2B · 2 × 2–4 pull-ups ou jumping · 2 × 2–4 C2B ou jumping (2e série synchro) · 1 série synchro : 4 T2B / 3 pull-ups / 3 C2B.\nSKILL HANG POWER CLEAN : 5 jump high pulls + 3 · 5 hang muscle cleans + 3 · 5 hang power cleans from top + 3.\nBUILD-UP : 3–5 séries pour monter vers la charge WOD (80 %).\nFLOW CHECK : 2 tours · 2 hang power cleans chacun + 2 reps gym synchro par mouvement.",
 focus="▸ Ouvrir les hanches avant de solliciter les bras.\n▸ Fractionner la gym avant l’échec.")
P["2026-12-16"]=W("What Happens in Vegas…","fortime","time",
 "Équipes de 3 · For time + reps\nBikeErg : 400/320 cal en relais (cible de l’équipe)\nEn parallèle : transporter les 5 disques (1 × 20, 2 × 15, 1 × 10, 1 × 5 kg) sur 3 m puis retour, 2 disques maximum à la fois, posés au sol.\nUn passage des 5 disques = 1 rep\n\nScore 1 : temps pour finir les calories\nScore 2 : reps de disques de l’équipe",
 stim="Finir la distance avant 20 min et accumuler des transports propres. Deux scores séparés : le temps machine et les reps de disques. Le test d’allure fixe une cible réalisable en 20–23 min avec les relais.",
 vers="Scaling : distance, charge et cible à 75 % pour les équipes de 3. Relais libres.",
 coach="DÉROULÉ 60' : 0–4 brief · 4–8 général · 8–17 relais et test · 17–20 installation · 20–45 WOD · 45–47 récupération · 47–57 scales · 57–60 étirements.\nLOGISTIQUE (18 athlètes · 9 BikeErg · 9 rameurs) : à 3, un vélo + un porteur actif + un repos, rotation 60–90 s, cible machine à 75 %. 5 disques par équipe.\nWARM UP 0–12 : 10 Samson stretch lunges · squats · good mornings · hollow rocks · push-ups · ring rows. Mobilité : Samson + alt Sagittarius.\nPARTNER FLOW : 8/6 cal facile + 8/6 moyen + 8/6 fast en relais au bike, puis relais de disques, 5 disques chacun × 2.\nPRACTICE ROUND : 3 min, 1 min bike et relais de disques.\nSKILL SCALES 52–57 : front scales + back scales, appui au rig si besoin.",
 focus="▸ Garder le compteur machine cumulatif.\n▸ Coordonner les relais et compter les disques.\n▸ Poser chaque disque avant de repartir.")
P["2026-12-16"]["s2"]={"t":"reps","l":"Reps de disques de l’équipe"}  # 2 scores dans la même carte (Timoté)
P["2026-12-17"]=W("Push Press Heavy","strength","load",
 "Every 2:30 × 6\nPush press du sol : 5-4-3 – 5-4-3\n75-80-85 % – 80-85-90 %\n\nScore : ta charge la plus lourde sur 3 reps (kg)",
 stim="Force des épaules. Séries de 3 lourdes.",
 vers="Scaling : charge, squat to target ou front squat.",
 coach="WARM UP 0–11 : 30 s Spiderman stretches · air squats · plate press · plate around head · plate overhead walk · air squat. 40 s mobilité cheville par côté · poignets.\nSKILL PUSH PRESS 11 : 4 × dip hold 3 s · barre overhead hold 30 s · 4 dip & drive + 3 · 4 push press + 3.\nBUILD-UP 28 : sur rack, monter en charge pendant 7 min.\nSKILL INVERSION 50–58 : EMOM 6 · 30 s pike hold / handstand au mur / free hold / variante adaptée · 30 s I-W-T-Y allongé au sol.",
 focus="▸ Reculer les hanches, ouvrir les genoux.\n▸ Pousser la barre au-dessus du milieu du pied, verrouiller les coudes.\n▸ Prioriser l’amplitude avant la charge.",
 link={"k":"lift","mv":"Push Press","r":3})
P["2026-12-18"]=W("WOD de Noël 🎄","fortime","time",
 "Joyeux Noël à toute la team CFSB ! 🎅🎄\n\nScore : temps total")
P["2026-12-18"]["theme"]="xmas"  # carte du WOD décorée Noël (Timoté, 17/12)
P["2026-12-19"]=W("Big Freshy","fortime","time",
 "Team of 2 · 4 rounds for time · cap 13\n20 wall-balls synchro\n15 DB snatches alternés synchro\n20 shoulder to overhead à partager (40/60 kg, RX+ 45/70 kg)\n\nScore : temps de l’équipe",
 stim="Effort cardio, intensité haute sur le haut du corps. RX : garder les séries unbroken. Scaled : couper en 2 séries. Viser 9–11 min.",
 vers="Scaling : charge · 21 ou 17 wall-balls · 16 ou 12 snatches · charge barre 60 % max.",
 coach="WARM UP 4–14 : à 2, AMRAP 6 · 5 ball squats / 5 ball ground to overhead / 5 ball press / 8 knuckle drags alternés. Mobilité 40 s : 90/90 · scorpion.\nSKILL WALL-BALL : 5 ball thrusters hold en haut · 5 WB + 10 WB synchro.\nSKILL DB SNATCH : 8 DB deadlifts alternés · DB high pull + 1 snatch × 3 par côté · 6 DB snatches + 6 synchro.\nBUILD-UP : 5 dip & drive sans tendre les bras · 5 drop jerks · 5 push jerks · 5 push jerks from top · 5 push jerks + 5 cyclés · 6 min pour monter à 60 %.\nTEST : 10 WB synchro · 8 snatches synchro · 3 shoulder to overhead chacun.\nRETOUR AU CALME : 1 min elevated pigeon par côté · 1 min banded shoulder stretch par bras · 1 min floor wrist stretch · respiration.",
 focus="▸ Bras relâchés au retour de la balle.\n▸ DB proche du corps, extension de hanche avant le tirage.\n▸ Tronc vertical et stable, épaules engagées en haut.",cap="13 min")
P["2026-12-20"]=None
P["2026-12-21"]=W("Double-Unders × Box × Rope","fortime","time",
 "10 rounds for time · cap 12\n25 double-unders\n5 box jumps (61/76 cm)\n7 pull-ups (RX+ : + 3 strict)\n\nScore : temps total\n\nAccessoire · 3 séries pour la qualité (cap 10)\n20 sit-ups · 30 flutter kicks · 30 s gainage latéral droite + 30 s gauche",
 stim="7–12 min. Chaque tour en 1 min 10 max. Épaules détendues à la corde, réception stable sur la box. 1 box pour 2.",
 vers="Scaling : 30 s de tentatives de DU ou moins de reps · box plus basse · 5 pull-ups ou 7 jumping pull-ups.",
 coach="WARM UP 0–14 : 40 s ankle rocks par côté + Spiderman stretches, puis AMRAP 3 · 10 mountain climbers · 10 air squats · 10 push-ups. 30 s calf raises → plate taps → step-ups → box jumps avec step-down.\nSKILL DOUBLE-UNDER : 30 s single-unders → speed singles → single-single-double → 3 × 10–15 DU ou tentatives de 20 s.\nSKILL PULL-UP : 3 × 5 kip swings · 3 × (1 kip + 1–2 pull-ups kip ou butterfly) · 3 × 2–5 pull-ups ou jumping · 1 × 4–7 pull-ups.\nTEST ROUND : 1 tour du WOD pour vérifier le temps.",
 focus="▸ Tourner la corde avec les poignets, corps droit.\n▸ Réceptions silencieuses, pied entier sur la box.\n▸ Réduire hauteur ou reps si le tour se bloque.",cap="12 min")
P["2026-12-22"]=W("Partner Open 18.1","amrap","rounds",
 "AMRAP 20 with a partner\n8 toes-to-bar\n5 single-DB hang clean and jerks bras droit\n5 single-DB hang clean and jerks bras gauche\n12/14 cal Row\nDB 15/22,5 kg\n\nUn seul athlète travaille à la fois, répartition libre.\nScore : rounds + reps du binôme",
 stim="10–14 tours par binôme. Cadence régulière puis accélérer sur les dernières minutes. Gym en moins de 90 s, les 10 reps DB en moins d’1 min.",
 vers="Scaling : 8 knee raises · charge DB · 10/8 calories.",
 coach="WARM UP 0–15 : AMRAP 5 relais de 100 m Row (viser 100 m pile, 5 burpees bonus max). AMRAP 3 relais : A chaise / B 5 sit-ups + 10 air squats. AMRAP 2 : A planche / B 10 DB press. 40 s wrist rocks, scap shrugs, leg raises alternés.\nSKILL TOES-TO-BAR : 2 × 5 kip swings · 2 × 5 partial T2B · 5 T2B · 2 × 5 cyclés (singles si besoin) · 1 série de 4.\nSKILL SINGLE-DB C&J : 10 DB deadlifts alternés · 5 hang cleans par côté · 5 jump-punch-land sans DB · 5 push jerks par côté · 5 hang clean & jerks par côté.\nMINI ROUND : chacun 5 T2B adaptés · 5 DB hang C&J par bras · 5 cal Row.",
 focus="▸ Petites séries de gym répétables.\n▸ Ramer vite sans compromettre les mouvements suivants.")
P["2026-12-23"]=W("12 Days of CrossFit","fortime","time",
 "12 Days of CrossFit · cap 25\n1 wall walk\n2 candlesticks (déb : sit-up + se relever)\n3 burpees\n4 push-ups\n5 walking lunges\n6 air squats\n7 sit-ups\n8 jumping squats\n9 jumping lunges\n10 broad jumps\n11 DB push presses (15/22,5 kg)\n12 DB squats (15/22,5 kg)\n\nOrdre : 1 / 2-1 / 3-2-1 / … / 12-11-…-1\nScore : temps total",
 stim="Spécial Noël. 20–25 min (débutants 25). Aller vite jusqu’au tour de 7 puis gérer la fatigue des épaules et des quadriceps. À chaque tour, commencer par le nouveau mouvement puis redescendre jusqu’au n°1. Se partager les DB si besoin.",
 vers="Scaling : variantes débutants indiquées, ou amplitude réduite adaptée.",
 coach="WARM UP 0–15 : 2 séries de 20 s jumping jacks, mountain climbers, Spiderman stretches, air squats. 40 s wrist rocks. AMRAP 4 : 1 inchworm (RX ½ ou 1 wall walk) · 5 prone angels · 10 sit-ups · 5 burpees step.\nSKILL : 5 × 1 DB push press par côté · 2 × 5 DB push presses · 4 reverse lunges · 4 walking lunges · 4 broad jumps · 4 squat jumps · 4 jumping lunges · 4 DB squats.\n5 min : tester 1–3 reps de chaque mouvement n°1 à 10 et répéter le comptage.",
 focus="▸ Finir l’extension des hanches sur chaque rep debout.\n▸ Garder du rythme sur les blocs de 7 reps ou moins.\n▸ Le genou suit l’axe des orteils.",cap="25 min")
P["2026-12-24"]=None  # Turkish Get-up déplacé au samedi 26 comme dans le doc (Timoté, 18/12)
P["2026-12-26"]=W("Turkish Get-up × DB","fortime","time",
 "5 rounds for time · cap 23\n6 DB Turkish get-ups alternés\n12 DB box step-overs (51/61 cm)\n24 DB snatches alternés\n1 DB · 15/22,5 kg\n\nScore : temps total\n\nAccessoire · accumuler 100 hollow rocks (cap 3), ou tuck rocks",
 stim="18–23 min. Tronc et épaules stables. Chaque atelier en 90 s max, tour 1 en 3 min 30–4 min environ. Charge modérée pour enchaîner les snatches. Ajuster dès que le Turkish get-up devient instable.",
 vers="Scaling : charge · hauteur · TGU sans charge ou overhead reverse lunge · 5/4 TGU ou 12 OVH reverse lunges · 10/8 DB box step-overs · 20/16 DB snatches.",
 coach="WARM UP 0–9 : 40 s thoracic rotations + Spiderman stretches, puis 2 × (6 box step-overs · 6 DB strict presses · 6 overhead reverse lunges · 6 single-arm DB deadlifts).\nSKILL TURKISH GET-UP : floor press → coude → main → hip bridge → demi-genou → debout, puis chemin inverse. Tester à vide.\nLOADING : 3 × 2 TGU alternés, léger puis charge WOD.\nSKILL DB SNATCH 20–25 : DB deadlift high pull · 10 muscle snatches · 8 power snatches · 6 alternés.\nPRACTICE ROUND 25–28 : 3 TGU · 6 step-overs · 12 snatches (ou demi-volume).",
 focus="▸ Regarder la DB pendant tout le Turkish get-up, coude tendu.\n▸ Hanches sous les épaules au départ du snatch.\n▸ Précision avant vitesse.",cap="23 min")
P["2026-12-25"]=None
P["2026-12-27"]=None
P["2026-12-28"]=W("Scaredy O’Connor","fortime","time",
 "3 rounds for time\n15 thrusters (30/42,5 kg)\n15 pull-ups\n800/1 000 m BikeErg ou 400/500 m Row\n\nScore : temps total",
 stim="10–15 min. Thrusters légers en 1–2 séries, pull-ups en 3 séries maximum avec pauses courtes. Machine en moins de 2 min 20. Dépasser légèrement son rythme habituel en gardant la technique.",
 vers="Scaling : charge · reps de pull-ups · distance machine. Première série de thrusters enchaînée.",
 coach="LOGISTIQUE : 9 BikeErg + 9 rameurs, chacun garde sa machine.\nWARM UP 0–11 : 2 séries · 45 s BikeErg ou Row facile/modéré · PVC 5 reps deadlift / clean / front squat / press / good morning. Mobilité : Spiderman stretches + PVC pass-throughs.\nSKILL KIPPING PULL-UP 11–29 : en binômes, 2 passages par étape de 5–8 reps · active hang → kip swings → kip + pull-up → cycling.\nSKILL THRUSTER : 5 reps + 3 seul · front squat → push press → thruster → thrusters cyclés.\nBUILD-UP : every 1:30 × 3 · 5 thrusters vers la charge WOD.\nPRACTICE ROUND 27–29 : 5 thrusters · 5 pull-ups adaptés · 200/250 m BikeErg ou 100/125 m Row.",
 focus="▸ Utiliser les hanches sur le thruster et la traction.\n▸ Garder l’amplitude complète malgré l’essoufflement.")
P["2026-12-29"]=W("Row × Double-unders","fortime","time",
 "For time\n40 cal Row ou BikeErg\n200 double-unders\n40 cal Row ou BikeErg\n\nScore : temps total",
 stim="5–10 min. Effort très intense dès le départ. Chaque passage machine en 2 min 30 max et corde en 4 min max. Réduire calories et volume de DU pour garder la vitesse.",
 vers="Scaling : 35 ou 30 calories · DU réduits · ou 300 / 250 / 200 single-unders.",
 coach="LOGISTIQUE : deux vagues de 9 sur les rameurs.\nWARM UP 0–14 : Row en relais · 30 s bunny hops / bear crawl / frog / push-ups / single-unders / mountain climbers. EMOM 4 : 45 s shuttle run / 45 s planche → DU. Mobilité : calf floor stretch + wrist circles.\nTECHNIQUE 14–23 : Row · catch hold → 5 strokes · catch pause → finish hold → 5 strokes · 5 cal full strokes. Bike · 5 cal accélération progressive · 5 cal guidon paumes de main · 5 cal fast. Corde · 30 s 2 SU + 1 DU · 30 s DU · 45 s DU.\nTEST 23 : 15 cal · 50 DU · 15 cal en relais dans le binôme.\nSKILL PRESS TO HANDSTAND 50–58 : Déb · handstand au mur (face / dos), différentes largeurs de mains. Inter · free hold, drills face au mur ou avec partenaire. RX · straddle compression → plate drill → box drill → press assisté.",
 focus="▸ Épaules devant les hanches au catch, retour bras puis buste puis jambes.\n▸ Coudes près du corps à la corde.\n▸ Même puissance sur les deux passages machine.")
P["2026-12-30"]=W("EMOM 30","emom","check",
 "EMOM 30 (6 tours de 5 stations)\n1. 15 wall-balls (RX 20)\n2. 16 DB hang clean & jerks alternés (15/22,5 kg)\n3. 12 sandbag walking lunges (10/20 kg)\n4. 12/9 cal SkiErg ou Echo Bike\n5. 12 burpees to target\n\nScore : coche si tu as tenu les 30 minutes",
 stim="Gros WOD de pacing : maintenir une allure et un nombre de reps constants. 40 s de travail maximum par minute.",
 vers="Scaling : réduire calories, reps et charge DB. Choisir une charge et des reps tenables sur 30 min.",
 coach="WARM UP 0–12 : every 2:00 × 3 · 10 med-ball squats + 10 DB deadlifts alternés + 10 DB jerks 2 mains, burpees le reste du temps.\nSKILL 12–23 : 2 × 5–8 wall-balls · 8 walking sandbag lunges · 5 burpees target · 8 hang cleans (4 par côté) · 8 jerks (4 par côté) · 8 DB hang C&J (4 par côté).",
 focus="▸ Charge et reps tenables sur 30 min.\n▸ Garder 20 s de récup à chaque minute.")
P["2026-12-31"]=W("Erg × Air Squats","fortime","time",
 "3 rounds for time\n1 600/2 000 m BikeErg ou 800/1 000 m Row\n80 air squats\n\nScore : temps total\n\nAccessoire · accumuler 50 weighted AbMat sit-ups (DB ou med-ball, sans charge pour les débutants)",
 stim="17–24 min. Machine en 5 min max et chaque tour en 8 min max. Couplet long à gros volume. Garder une amplitude de squat complète malgré les jambes lourdes.",
 vers="Scaling : 1 400/1 200 m ou 1 200/1 000 m · 65 ou 50 air squats.",
 coach="LOGISTIQUE : 9 BikeErg + 9 rameurs, départ unique.\nWARM UP 4–13 : 5 min en continu · 30 s BikeErg/Row facile · 10 walking lunges · 3 elbow-instep + hamstring stretches par côté · ankle rocks. Puis tester la demi-distance WOD à l’allure cible.\nSKILL AIR SQUAT 13–19 : 4 × 20 s lent → modéré → rapide → très rapide, 30 s de repos et corrections.",
 focus="▸ Reprendre vite la machine après les squats.\n▸ Hanches sous les genoux, se redresser complètement, genoux alignés.")
P["2027-01-01"]=W("Deadlift × Push-up","fortime","time",
 "4 rounds for time · cap 12\n25 deadlifts (56/84 kg, RX+ 70/100 kg)\n25 push-ups\n\nScore : temps total\n\nAccessoire · 3 séries de 12 ring rows difficiles, en alternance avec ton partenaire",
 stim="8–12 min (environ 50 % du 1RM). Chaque atelier en 90 s max. Première série de deadlifts enchaînée ou avec une pause très courte. Fractionner les push-ups tôt pour garder le corps aligné.",
 vers="Scaling : 21 ou 17 deadlifts · 20 ou 15 push-ups sur AbMat, box, mur ou floor press.",
 coach="LOGISTIQUE : postes individuels, variante DB si manque de barres.\nWARM UP 4–14 : 30 s Spiderman stretches · scorpion stretches · leg swings · jumping jacks, puis single-leg toe touches · reverse lunges · push-ups to down dog · good mornings · up-downs.\nSKILL DEADLIFT 14–21 : 20 s setup hold → 3 × 10 deadlifts (vide puis léger) · monter à 50 %.\nLOADING + PUSH-UP 21–30 : 3 séries · 3–4 push-ups, 10 deadlifts, 3–4 push-ups, 1 min de repos, charge progressive.",
 focus="▸ Barre proche des jambes, gainer avant de décoller.\n▸ Petites séries avant la perte de technique, corps en un bloc aux push-ups.",cap="12 min")
P["2027-01-02"]=W("Worm × Push-up","fortime","time",
 "Team of 3 · 4 rounds for time · cap 20\n25 worm deadlifts\n10 push-ups (A)\n25 worm squats\n14 push-ups (B)\n25 worm jerks\n18 push-ups (C)\n\nScore : temps de l’équipe",cap="20 min")  # box ouverte le 2 janvier finalement (Timoté, 18/12) : séance détaillée « SAMEDI 2 JANVIER » du doc
P["2027-01-03"]=None
P["2027-01-04"]=W("Row × Thrusters × Pull-ups","fortime","time",
 "Team of 2 · for time · cap 10\nA : 800 m Row / B : 1 600 m BikeErg\n40 thrusters (30/42,5 kg) : 20 synchro + 20 à partager\n30 pull-ups (RX : chest-to-bar) : 15 synchro + 15 à partager\n\nScore 1 : temps de l’équipe\n\nPuis 2 min de repos et 8 min pour trouver ton 1RM thruster (score 2)",
 stim="7–9 min, intensité forte. 3 min 30 max sur la machine. Tenir le synchro au maximum et partager le reste, finir fort sur la gym. Puis heavy.",
 vers="Scaling : 700 m ou 600 m · 30 thrusters · 20 pull-ups.",
 coach="SKILL PULL-UP 14–30 : kipping efficace, presser la barre au retour (kip et butterfly).\nSKILL THRUSTERS : garder la barre sur les clavicules jusqu’à l’extension.\nTEST : 200 m Row / 400 m bike · 10 thrusters (5/5) · 6 pull-ups (3/3).",
 focus="▸ Petites séries avant la perte de technique.\n▸ Garder le trajet de barre et l’amplitude des thrusters.",cap="10 min",
 more=[W("1RM Thruster","strength","load","8 min pour trouver ton 1RM thruster\n\nScore 2 : ta meilleure charge réussie (kg)",link={"k":"lift","mv":"Thruster","r":1})])
P["2027-01-05"]=W("Row/Bike, Box & Clean","fortime","time",
 "For time · cap 16\n50/40 cal Row\n50/40 cal BikeErg\n50 box jump-overs (51/61 cm)\n30 cleans (35/50 kg)\n\nScore : temps total",cap="16 min")
P["2027-01-06"]=W("Wall Walks & BikeErg","interval","reps",
 "5 rounds for reps\n1:00 wall walks\n0:15 de repos\n1:00 BikeErg (calories)\n0:15 de repos\n\nScore : total wall walks + calories BikeErg")
P["2027-01-06"]["timer"]={"type":"interval","irounds":10,"iwork":60,"irest":15}
P["2027-01-07"]=W("Hang Clean & Burpees","fortime","time",
 "For time · cap 10\n9-15-21\nHang squat cleans (29/43 kg)\nBar-facing burpees\n\nScore : temps total",cap="10 min")
P["2027-01-08"]=W("Heavy Snatch","strength","load",
 "6 × 1 snatch @ 70 %, toutes les 30 s\n1 min de repos\n5 × 1 snatch @ 75 %, toutes les 40 s\n1 min de repos\n4 × 1 snatch @ 80 %, toutes les 50 s\n1 min de repos\n4 × 1 snatch @ 85 % et +, toutes les 1 min\nPower ou squat snatch\n\nScore : ta charge la plus lourde réussie (kg)",
 link={"k":"lift","mv":"Snatch","r":1})
P["2027-01-09"]=W("Open Partner","amrap","rounds",
 "AMRAP 12 à partager avec ton partenaire\n150 wall-ball shots (6/9 kg)\n90 double-unders\n30 bar muscle-ups\n\nUn seul partenaire travaille à la fois, partage libre.\nScore : rounds + reps du binôme")
P["2027-01-10"]=None
P["2027-01-11"]=W("Squat & Shoulder-to-Overhead","fortime","time",
 "4 rounds for time\n50 air squats\n25 shoulder-to-overheads (35/52,5 kg)\n\nScore : temps total")
P["2027-01-12"]=W("Hang Clean & Burpees","amrap","rounds",
 "Team of 2\nAMRAP 7\n12 KB swings synchro (16/24 kg)\n12 box jumps à partager\n12 toes-to-bar (6 synchro / 6 à partager)\n\n1 min de repos\n\nAMRAP 7\n12 burpees synchro\n12 KB squats synchro\n10 toes-to-bar (5 synchro / 5 à partager)\n\nScore 1 : rounds + reps du 1er AMRAP\nScore 2 : rounds du 2e AMRAP")
P["2027-01-12"]["s2"]={"t":"rounds","l":"Rounds du 2e AMRAP"}
P["2027-01-13"]=W("GHD, Push-up & Box Jump","amrap","rounds",
 "AMRAP 10\n15 V-ups\n10 DB snatches\n5 box jumps (60/75 cm)\n\nScore : rounds + reps")
P["2027-01-14"]=W("Two Long Erg Efforts","emom","check",
 "EMOM 20\n1. 14/12 cal Row\n2. 14 burpees\n\nScore : coche si tu as tenu les 20 minutes")
P["2027-01-15"]=W("Helen — Winter","fortime","time",
 "3 rounds for time · cap 17\n800/1 000 m BikeErg ou 400/500 m Row\n21 KB swings (16/24 kg)\n12 pull-ups (RX+ : chest-to-bar)\n\nScore : temps total",cap="17 min")
P["2027-01-16"]=W("The CrossFit Total","strength","load",
 "1RM deadlift · toutes les 2:45\n5-3-2-1-1\n75 % - 85 % - 90-95 % - 100 % - 100 % et +\n\nScore : ta charge la plus lourde réussie (kg)",
 link={"k":"lift","mv":"Deadlift","r":1},
 more=[W("AMRAP 11","amrap","rounds","AMRAP 11\n12/9 cal Bike\n8 DB shoulder-to-overheads par côté (15/22,5 kg)\n8 DB squats\n\nScore : rounds + reps")])
P["2027-01-17"]=None
# Semaine du 18 au 24 janvier (doc relu le 31/12) : séances détaillées dans l'ordre du doc ; la 7e (DB Step-over & L Pull-up) tombe le dimanche → ignorée
P["2027-01-18"]=W("Hang Clean & Burpees","fortime","time",
 "For time · cap 10\n9-15-21\nHang squat cleans (29/43 kg)\nBar-facing burpees\n\nScore : temps total",cap="10 min")
P["2027-01-19"]=W("Knees-to-Elbows & Barbell","fortime","time",
 "For time\n21 knees-to-elbows\n15 front squats\n9 thrusters\n15 front squats\n21 knees-to-elbows\nBarre : 56/84 kg\n\nScore : temps total")
P["2027-01-20"]=W("Erg, Ring Dip & Deadlift","fortime","time",
 "3 rounds for time\n400/500 m Row ou 800/1 000 m BikeErg\n25 ring dips\n10 deadlifts (102/143 kg)\n\nScore : temps total")
P["2027-01-21"]=W("Double-Under, Pistol & Carry","fortime","time",
 "Team of 2 · 4 rounds for time\n40 box jumps à partager\n30 goblet squats synchro (15/22,5 kg)\n15 pull-ups synchro\n\nScore : temps de l’équipe")
P["2027-01-22"]=W("Partner Open 13.1","amrap","reps",
 "AMRAP 17 with a partner, à partager\n40 burpees to target (20 synchro / 20 à partager)\n30 snatches (20/35 kg)\n30 burpees to target (15/15)\n30 snatches (35/60 kg)\n20 burpees to target (10/10)\n30 snatches (40/70 kg)\n10 burpees to target (5/5)\nMax snatches (52,5/82,5 kg)\n\nScore : total de reps du binôme")
P["2027-01-23"]=W("Death by Clean & Jerk","emom","rounds",
 "Every 2:00 until failure · 10 tours max\n9/12 cal Row ou BikeErg\n1 clean and jerk (43/61 kg)\n+1 clean and jerk à chaque tour\nArrêt au premier intervalle non terminé\n\nScore : tours complétés + reps du tour manqué")
P["2027-01-23"]["timer"]={"type":"emom","every":120,"rounds":10}
P["2027-01-24"]=None
# Séances CARDIO (doc « CARDIO & CORE ABS PROGRAMMATION », Timoté 12/12) : uniquement la partie SÉANCE, ajoutée en workout supplémentaire
CARDIO={
 "2026-12-14":W("Cardio Samarox","amrap","reps",
  "2 rounds :\nAMRAP 2' : KB swings\nAMRAP 2' : ski ou Echo bike\n\n2 rounds :\nAMRAP 2' : farmer carry (32/24 kg)\nAMRAP 2' : burpees target\n\n30'' de repos entre chaque AMRAP · 8 × 2' · 20 min\n\nScore : total de reps et de calories"),
 "2026-12-15":W("Cardio Samarox","amrap","meters",
  "Team of 2 · AMRAP 21'\nA : 3 × (10 plate ground-to-overhead + 5 burpees on plate) puis 20 wall-balls (≈ 3')\nB : max distance au ski / Echo bike / bike\nOn échange à chaque passage\n\nInter : 3 burpees + 15 WB · Déb : 6 + 3 + 12\n\nScore : distance totale de l'équipe (m)"),
 "2026-12-16":W("Cardio Samarox","fortime","time",
  "For time · cap 20'\n2 rounds :\n1 000 m row\n20 burpees\n40 wall-balls\n60 sandbag / slamball lunges\n\nObjectif : negative split (meilleur temps au 2e round)\n\nScaling : 800 m · 15 burpees · 30 WB (inter) / 20 WB (déb) · 40 lunges (inter) ou sandbag squats / air lunges (déb)\n\nScore : temps total",cap="20 min"),
 "2026-12-17":W("Cardio Samarox","amrap","rounds",
  "AMRAP 25'\n5 double DB devil's press\n10 reverse lunge step-ups (2 × 15/10 kg)\n15 burpee box jumps\n20 cal bike\n\nObjectif : 4 à 6 rounds\n\nScore : rounds + reps"),
}
CARDIO.update({
 "2026-12-21":W("Cardio Samarox","fortime","time",
  "3 rounds :\n20 cal row\n15 burpees over rower\nInter : 15/12 · Déb : 12/9\n2' de repos\n\n3 rounds :\n20 cal bike\n15 jumping squats\n2' de repos\n\n3 rounds :\n20 wall-balls\n15 WB lunges\n\nScore : temps total (repos compris)"),
 "2026-12-22":W("Cardio Samarox","emom","check",
  "EMOM 18' (6 tours de 3 stations)\n1. 18/15 cal bike\n2. 6-9 burpee box jump overs\n3. 12-18 KB lunges\n\nScore : coche si tu as tenu les 18 minutes"),
 "2026-12-28":W("Cardio Samarox","emom","check",
  "EMOM 25' (5 tours de 5 stations)\n1. 12/9 cal Echo bike / SkiErg (ou 9/6)\n2. 20 m slam walking lunges\n3. 9 burpee box jumps (ou 6)\n4. 20 WB push press\n5. Repos\n\nScore : coche si tu as tenu les 25 minutes"),
 "2026-12-29":W("Cardio Samarox","fortime","time",
  "For time · cap 22' (ordre libre)\n60 DB snatches\n60 box jumps\n60 m DB lunges\n60 wall-balls\n\nAvant chaque mouvement : 1 000 m bike ou 500 m row / ski\n\n30' : 30 reps de chaque\n\nScore : temps total",cap="22 min"),
 "2026-12-30":W("Cardio Samarox","fortime","time",
  "3 rounds :\n30 burpees\n500 m row\n1 000 m bike\n2' de repos\n\nScaled : 400 m row · 800 m bike\n\nObjectif par round : moins de 6' (H) / 6'30 (F), même temps à chaque round\n\nScore : temps total (repos compris)"),
 "2027-01-04":W("Cardio Samarox","interval","meters",
  "3 rounds · 24'\n3' ON / 1' OFF : 10 devil's press (2 × 17,5/12,5 kg) puis max distance bike\n3' ON / 1' OFF : 20 thrusters (2 × 17,5/12,5 kg) puis max distance row\n\nScore : distance totale bike + row (m)"),
 "2027-01-05":W("Cardio Samarox","fortime","time",
  "4 rounds :\n400 m run\n21 KB swings\n12 burpee box jumps\n4' de repos\n\nInter : 400/200 m en alternance · 15 swings · 9 burpee box jumps\nDéb : 200 m · 12 swings · 6 burpee box jumps\n\nObjectif : moins de 3'30 par round\n\nScore : temps total (repos compris)"),
 "2027-01-06":W("Cardio Samarox","emom","cal",
  "EMOM 19' (4 rounds)\n1. 12/9 cal ski / Echo bike\n2. 20 wall-balls\n3. 15 double DB hang cleans (22,5/15 kg)\n4. Max cal row\n5. Repos\n\nInter : 9/7 cal · 15 WB · 15/10 kg\nDéb : 40'' · 10 WB · 10/5 kg\n\nObjectif par round : RX 20/16+ cal row · Inter 16/13+ · Déb 13/10+\n\nScore : total de calories au row"),
 "2027-01-07":W("Cardio Samarox","emom","check",
  "5 blocs de 5' · 25'\n1. 5' : 2 200 m bike ou 1 000 m ski\n2. 5' : 1 000 m row\n3. EMOM 5' : 15 m burpee broad jumps (inter 10 m, déb 30'' d'effort)\n4. EMOM 5' : 20 DB lunges sur le dos (inter 16, déb 12 sans charge)\n5. EMOM 5' : 20 wall-balls (inter 15, déb 12)\n\nScore : coche si tu as tenu les 25 minutes"),
 "2027-01-11":W("Cardio Samarox","emom","reps",
  "EMOM 10' (5 tours de 2 stations)\n1. Cal bike\n2. Double DB step overs\n\nPuis 3 rounds :\n6 lateral step downs par côté\n12 double DB rowings\n1'30 à 2' de repos\n\nScore : total calories + step overs de l'EMOM"),
 "2027-01-12":W("Cardio Samarox","fortime","time",
  "Partie 1 · de 0' à 11' · for time\n2 000 m row ou 4 000 m bike\nScaling : 1 800 / 3 600 m ou 1 600 / 3 200 m\n\nPartie 2 · de 11' à 30' (19')\n3 rounds :\n40 KB swings\n30 wall-balls\n20 burpees\n(l'athlète B commence par les wall-balls)\nScaling : 30/20/10 ou 25/15/5\nTemps restant, AMRAP : distance sur l'autre ergo · 60 DU\n\nScore 1 : temps de la partie 1\nScore 2 : distance sur l'autre ergo (m)"),
 "2027-01-13":W("Cardio Samarox","interval","meters",
  "Team of 2\n2 × AMRAP 2' / 2' OFF :\n20/15 cal row + bike (scaling 15/12 cal)\nPuis max distance sled push ping pong\n\n2 × AMRAP 2' / 2' OFF :\n20 DB snatches synchro (scaling 16)\nPuis max burpees synchro (scaling ping pong)\n\nScore 1 : distance totale de sled push (m)\nScore 2 : total de burpees"),
 "2027-01-14":W("Cardio Samarox","interval","reps",
  "2 rounds :\nAMRAP 2' / 2' de repos : 25/20 cal bike puis max DU\nAMRAP 2' / 2' de repos : 25/20 cal bike debout, damper 10, puis max walking lunges\n\nScaling inter : 20/15 cal\n\nScore : total DU + lunges"),
})
CARDIO["2027-01-04"]["timer"]={"type":"interval","irounds":6,"iwork":180,"irest":60}
CARDIO["2027-01-07"]["timer"]={"type":"emom","every":60,"rounds":25}
CARDIO["2027-01-12"]["timer"]={"type":"fortime","cap":30}
CARDIO["2027-01-12"]["s2"]={"t":"m","l":"Distance sur l'autre ergo"}
CARDIO["2027-01-13"]["timer"]={"type":"interval","irounds":4,"iwork":120,"irest":120}
CARDIO["2027-01-13"]["s2"]={"t":"reps","l":"Burpees synchro"}
CARDIO["2027-01-14"]["timer"]={"type":"interval","irounds":4,"iwork":120,"irest":120}
CARDIO["2026-12-14"]["timer"]={"type":"interval","irounds":8,"iwork":120,"irest":30}  # 8 AMRAP de 2' avec 30'' de repos (Timoté)
for d,c in CARDIO.items():
    if P.get(d): P[d]["more"]=(P[d].get("more") or [])+[c]
    elif d not in P: P[d]=c  # WOD de la box pas encore écrit : le Cardio est seul ce jour-là, il repassera en 2e quand le WOD sera ajouté
# Box fermée (Timoté, 8 déc.) : pas de WOD — le 2 janvier est finalement ouvert (Timoté, 18 déc.)
for d in ["2026-12-31","2027-01-01"]:P[d]=None
# Relectures demandées depuis l'appli (bouton « Relire le document ») : l'appli réapplique ces périodes une fois
FORCE=[{"id":"r20261224a","from":"2026-12-24","to":"2027-01-20"}]  # ex. {"id":"r…","from":"2027-01-04","to":"2027-01-09"} (garder les 10 dernières)
out={"source":"https://docs.google.com/document/d/1PeR7pes12crdN-O0X-VYJWL9_-_Q04cOrYq1YQkdMTM","updated":"2026-12-31","from":"2026-12-14","to":max(P),"wods":P,"force":FORCE[-10:]}
import os
json.dump(out,open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','prog.json'),'w'),ensure_ascii=False,indent=1)
print(len(P),sum(1 for v in P.values() if v))
