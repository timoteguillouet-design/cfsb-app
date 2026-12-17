# Génère wkprep.json : un plan de préparation pour chaque Hero et Girl de wods.json
import json, re, sys

# id, regex, libellé, secondes par rep (ou par mètre si dist), chargé ?, mobilité, préparation spécifique, conseil de découpage, adaptation
M = [
 ('mu_ring', r'ring muscle-ups?|(?<!bar )(?<!burpee )muscle-ups?', 'Muscle-ups', 6, False,
  ['Épaules : dislocations à l’élastique ×10', 'Poignets : rotations et appuis ×10'],
  '3 × 3 kipping swings aux anneaux + 3 transitions au sol (ou bande) · puis 2 × 1-2 muscle-ups',
  'Dès le début, découpe en petites séries (2-3) avant d’être cramé : un échec coûte plus cher qu’un repos de 5 s.',
  'Ring rows + dips, ou muscle-ups à l’élastique / transitions basses'),
 ('mu_bar', r'bar muscle-ups?', 'Bar muscle-ups', 5, False,
  ['Épaules : dislocations à l’élastique ×10', 'Dorsaux : étirement suspendu 30 s'],
  '3 × 5 kips « hips to bar » + 2 × 2 bar muscle-ups',
  'Séries courtes et régulières, garde 1-2 reps en réserve.',
  'Chest-to-bar ou pull-ups + dips au banc'),
 ('c2b', r'chest-to-bar', 'Chest-to-bar', 2.5, False,
  ['Épaules : dislocations à l’élastique ×10', 'Dorsaux : étirement suspendu 30 s'],
  '2 × 5 kips + 2 × 3-5 chest-to-bar',
  'Découpe tôt (5-5-4 plutôt que 14 d’un coup) pour garder la poignée.',
  'Pull-ups classiques ou ring rows'),
 ('bpu', r'burpee pull-ups?', 'Burpee pull-ups', 5, False,
  ['Hanches : world’s greatest stretch ×3/côté', 'Épaules : dislocations ×10'],
  '2 × 3 burpees + 2 × 3 pull-ups enchaînés',
  'Régularité avant tout : un rythme que tu peux tenir du début à la fin.',
  'Burpee + jumping pull-up ou ring row'),
 ('spu', r'strict pull-ups?', 'Pull-ups stricts', 3, False,
  ['Dorsaux : étirement suspendu 30 s', 'Omoplates : scap pull-ups ×10'],
  '2 × 3-5 pull-ups stricts, contrôle la descente',
  'Petites séries dès le départ, l’échec en strict arrive d’un coup.',
  'Pull-ups stricts avec élastique ou ring rows'),
 ('pu', r'pull-ups?', 'Pull-ups', 2.2, False,
  ['Dorsaux : étirement suspendu 30 s', 'Omoplates : scap pull-ups ×10'],
  '2 × 5 kips + 2 × 5 pull-ups (kipping ou butterfly, ce que tu feras dans le WOD)',
  'Pars sur des séries que tu peux répéter (ex. 7-7-7 plutôt que 21 puis 3-3-3) : on perd plus de temps quand les avant-bras lâchent.',
  'Jumping pull-ups, élastique ou ring rows'),
 ('t2b', r'toes-to-bars?|knees-to-elbows?', 'Toes-to-bar', 2.2, False,
  ['Dorsaux : étirement suspendu 30 s', 'Gainage : hollow hold 2 × 20 s'],
  '2 × 5 kips en hollow/arch + 2 × 5 toes-to-bar',
  'Séries courtes et rapides, lâche la barre avant que la poignée ne casse.',
  'Knee raises ou V-ups au sol'),
 ('ww', r'wall walks?|\bww\b', 'Wall walks', 6, False,
  ['Épaules : rotations bras tendus + dislocations ×10', 'Poignets : appuis et rotations ×10', 'Gainage : hollow hold 2 × 20 s'],
  '2 × 2 wall walks contrôlés (mains jusqu’à la ligne)',
  'Rythme régulier, redescends en contrôle : la fatigue des épaules arrive vite.',
  'Wall walks partiels ou planche pieds au mur'),
 ('hspu', r'handstand push-ups?', 'Handstand push-ups', 3.5, False,
  ['Épaules : rotations bras tendus + dislocations ×10', 'Poignets : appuis et rotations ×10', 'Cou : mobilité douce'],
  '2 × 30 s d’appui tête en bas contre le mur + 2 × 3-5 HSPU (avec abmat si besoin)',
  'Découpe tôt, repos courts : les HSPU s’effondrent vite quand on va à l’échec.',
  'HSPU avec abmats, pike push-ups sur box ou développé haltères'),
 ('dips', r'ring dips?|(?<!\w)dips', 'Dips', 2.5, False,
  ['Épaules : étirement des pectoraux au mur 30 s/côté', 'Poignets : rotations ×10'],
  '2 × 20 s de support aux anneaux + 2 × 3-5 dips',
  'Séries moyennes, verrouille bien les bras en haut pour récupérer.',
  'Dips à l’élastique, dips au banc ou push-ups'),
 ('pushup', r'hand-release push-ups?|ring push-ups?|push-ups?', 'Push-ups', 1.8, False,
  ['Épaules : étirement des pectoraux au mur 30 s/côté', 'Poignets : rotations ×10'],
  '2 × 8 push-ups, gainage serré',
  'Petites séries avant la brûlure (ex. 10 par 10) : une fois à l’échec, on enchaîne les singles.',
  'Push-ups sur les genoux ou mains surélevées'),
 ('burpee', r'burpees?', 'Burpees', 3.5, False,
  ['Hanches : world’s greatest stretch ×3/côté', 'Chevilles : flexion genou au mur ×10/côté'],
  '2 × 5 burpees, cherche un rythme économique (step-in/step-out possible)',
  'Ne sprinte pas les premiers : un rythme régulier (ex. 1 burpee toutes les 4 s) bat les accélérations.',
  'Burpees sans saut ou step-back'),
 ('boxjump', r'box jump(?:-overs?|s)?|box step-(?:ups?|overs?)', 'Box jumps', 2.8, False,
  ['Chevilles : flexion genou au mur ×10/côté', 'Mollets : rebonds légers 30 s'],
  '2 × 5 box jumps (rebond ou step-down), puis 3 à la hauteur du WOD',
  'Step-down plutôt que rebond quand la fatigue monte : tu protèges tes tibias et tu gardes le rythme.',
  'Box plus basse ou step-ups'),
 ('wb', r'wall[- ]ball(?: shots)?', 'Wall-balls', 3, True,
  ['Chevilles : flexion genou au mur ×10/côté', 'Hanches : squat profond tenu 30 s', 'Épaules : dislocations ×10'],
  '2 × 8 wall-balls (médecine-ball léger puis celui du WOD)',
  'Séries fixes (ex. 15 puis 10) avec 3-4 respirations de repos, pas d’échec : la balle ratée coûte cher.',
  'Médecine-ball plus léger ou cible plus basse'),
 ('thruster', r'thrusters?', 'Thrusters', 3, True,
  ['Chevilles : flexion genou au mur ×10/côté', 'Hanches : squat profond tenu 30 s', 'Haut du dos : rotations thoraciques ×10'],
  'Front squat + push press à la barre vide ×5, puis montée en charge : 2 × 3 à ~70 % puis 3 au poids du WOD',
  'Grosse première série si tu es frais, puis découpe avant la brûlure ; respire en haut, bras verrouillés.',
  'Barre plus légère ou thrusters haltères'),
 ('ohs', r'overhead squats?', 'Overhead squats', 3, True,
  ['Épaules : dislocations ×10', 'Chevilles : flexion genou au mur ×10/côté', 'Hanches : squat profond tenu 30 s'],
  'OHS au PVC ×10, Sots press ×5, puis montée en charge : 2 × 3 à ~70 % puis 3 au poids du WOD',
  'Mets la barre en haut proprement (push jerk) et reste dans des séries que tu tiens sans perdre la position.',
  'Barre plus légère, PVC ou front squats'),
 ('fsq', r'front squats?', 'Front squats', 2.8, True,
  ['Poignets/lats : étirement en position de rack 30 s', 'Chevilles : flexion genou au mur ×10/côté'],
  'Front squat barre vide ×8, puis 3 × 3 en montant jusqu’au poids du WOD',
  'Coudes hauts, buste droit ; pose la barre avant que le dos ne s’arrondisse.',
  'Charge plus légère ou goblet squats'),
 ('bsq', r'back squats?', 'Back squats', 2.8, True,
  ['Hanches : squat profond tenu 30 s', 'Chevilles : flexion genou au mur ×10/côté'],
  'Back squat barre vide ×8, puis 3 × 3 en montant jusqu’au poids du WOD',
  'Séries moyennes, sors la barre du rack sans précipitation.',
  'Charge plus légère ou air squats'),
 ('sqclean_th', r'(?:dumbbell )?squat clean thrusters?|clusters?', 'Squat clean thrusters', 4.5, True,
  ['Hanches : squat profond tenu 30 s', 'Poignets : rotations ×10', 'Haut du dos : rotations thoraciques ×10'],
  'Technique barre vide (ou haltères légers) : hang squat clean ×3 + thruster ×3, puis 3 × 2 en montant jusqu’au poids du WOD',
  'Touch and go seulement si c’est propre, sinon singles réguliers.',
  'Charge plus légère'),
 ('sqclean', r'squat cleans?|(?:dumbbell )?squat cleans?', 'Squat cleans', 4, True,
  ['Hanches : squat profond tenu 30 s', 'Poignets/lats : étirement en position de rack 30 s'],
  'Burgener à la barre vide (deadlift, hang, pull, squat clean) ×3, puis 3 × 2 en montant jusqu’au poids du WOD',
  'Singles réguliers rapides (ex. un toutes les 5-6 s) quand la charge est lourde ; touch and go seulement si c’est propre.',
  'Charge plus légère ou power clean + front squat'),
 ('hpc', r'hang power cleans?', 'Hang power cleans', 3, True,
  ['Poignets/lats : étirement en position de rack 30 s', 'Ischios : good mornings à vide ×10'],
  'Hang power clean barre vide ×5, puis 3 × 3 en montant jusqu’au poids du WOD',
  'Touch and go en petites séries ; repose la barre avant que le dos ne se courbe.',
  'Charge plus légère'),
 ('pc', r'power cleans?', 'Power cleans', 3.5, True,
  ['Poignets/lats : étirement en position de rack 30 s', 'Ischios : good mornings à vide ×10'],
  'Burgener à la barre vide ×3, puis 3 × 2 en montant jusqu’au poids du WOD',
  'Séries courtes touch and go, ou singles rapides si la charge est lourde.',
  'Charge plus légère'),
 ('cj', r'clean and jerks?|clean & jerks?', 'Clean & jerks', 5, True,
  ['Poignets/lats : étirement en position de rack 30 s', 'Épaules : dislocations ×10', 'Hanches : squat profond tenu 30 s'],
  'Clean + jerk à la barre vide ×3 de chaque, puis 3 × 2 en montant jusqu’au poids du WOD',
  'Singles réguliers : pose, souffle, recommence. Le jerk raté coûte plus cher qu’une pause de 3 s.',
  'Charge plus légère, ou power clean + push press'),
 ('clean', r'(?<!power )(?<!squat )(?<!hang )cleans?', 'Cleans', 4, True,
  ['Poignets/lats : étirement en position de rack 30 s', 'Hanches : squat profond tenu 30 s'],
  'Burgener à la barre vide ×3, puis 3 × 2 en montant jusqu’au poids du WOD',
  'Singles réguliers ou petites séries touch and go si c’est propre.',
  'Charge plus légère'),
 ('psn', r'power snatch(?:es)?', 'Power snatches', 3.5, True,
  ['Épaules : dislocations ×10', 'Haut du dos : rotations thoraciques ×10'],
  'Burgener snatch à la barre vide ×3, puis 3 × 2 en montant jusqu’au poids du WOD',
  'Touch and go en petites séries si la charge est légère, singles réguliers sinon.',
  'Charge plus légère ou haltère'),
 ('snatch', r'(?<!power )snatch(?:es)?', 'Snatches', 4.5, True,
  ['Épaules : dislocations ×10', 'Chevilles : flexion genou au mur ×10/côté', 'Hanches : squat profond tenu 30 s'],
  'Burgener snatch + OHS à la barre vide ×3, puis 3 × 2 en montant jusqu’au poids du WOD',
  'Singles réguliers : la régularité bat la vitesse sur l’arraché.',
  'Charge plus légère, power snatch ou haltère'),
 ('jerk', r'push jerks?|split jerks?|(?<!clean and )jerks?|shoulder-to-overheads?', 'Jerks', 3, True,
  ['Poignets/lats : étirement en position de rack 30 s', 'Épaules : dislocations ×10'],
  'Push press puis push jerk barre vide ×5, puis 3 × 3 en montant jusqu’au poids du WOD',
  'Touch and go en petites séries ; garde le rack haut pour récupérer.',
  'Charge plus légère ou push press'),
 ('pp', r'push press(?:es)?', 'Push press', 2.5, True,
  ['Poignets/lats : étirement en position de rack 30 s', 'Épaules : dislocations ×10'],
  'Strict press ×5 puis push press ×5 barre vide, puis 2 × 5 au poids du WOD',
  'Séries moyennes, utilise bien les jambes.',
  'Charge plus légère'),
 ('bench', r'bench press(?:es)?', 'Bench press', 2.5, True,
  ['Épaules : étirement des pectoraux au mur 30 s/côté'],
  'Bench barre vide ×10, puis 3 × 3 en montant jusqu’au poids du WOD (avec un pareur)',
  'Toujours un pareur ; arrête la série une rep avant l’échec.',
  'Charge plus légère ou push-ups'),
 ('sdhp', r'sumo deadlift high pulls?', 'Sumo deadlift high pulls', 2.5, True,
  ['Hanches : étirement des adducteurs 30 s/côté'],
  'SDHP barre vide ×8, puis 2 × 5 au poids du WOD',
  'Rythme régulier, les jambes lancent la barre.',
  'Charge plus légère'),
 ('dl', r'deadlifts?', 'Deadlifts', 2.5, True,
  ['Ischios : good mornings à vide ×10', 'Hanches : pont fessier ×10'],
  'Romanian deadlift barre vide ×8, puis 3 × 3 en montant jusqu’au poids du WOD',
  'Dos neutre avant tout ; découpe en séries que tu tiens sans arrondir le dos.',
  'Charge plus légère'),
 ('kbs', r'kettlebell swings?', 'Kettlebell swings', 2, True,
  ['Hanches : pont fessier ×10', 'Ischios : good mornings à vide ×10'],
  '2 × 10 swings (russes puis américains) au kettlebell du WOD',
  'Grosses séries possibles si la poignée tient ; lâche avant que les avant-bras ne brûlent.',
  'Kettlebell plus léger ou swings russes'),
 ('ghd', r'ghd sit-ups?', 'GHD sit-ups', 2.2, False,
  ['Gainage : hollow hold 2 × 20 s', 'Hanches : fente basse 30 s/côté'],
  '2 × 5 GHD sit-ups en amplitude partielle puis complète',
  'Amplitude contrôlée : pas plus de 15-20 en séance si tu n’en fais pas souvent (risque de courbatures sévères).',
  'Abmat sit-ups'),
 ('situp', r'sit-ups?|back extensions?', 'Sit-ups / back extensions', 1.8, False,
  ['Gainage : hollow hold 2 × 20 s'],
  '2 × 10 sit-ups (et back extensions si au programme)',
  'Rythme régulier, souffle à chaque rep.',
  'Amplitude réduite'),
 ('lunge', r'(?:overhead )?walking lunges?|lunge steps?', 'Fentes marchées', 1.8, False,
  ['Hanches : fente basse 30 s/côté', 'Chevilles : flexion genou au mur ×10/côté'],
  '2 × 10 fentes marchées à vide',
  'Pas réguliers, pose le genou doucement.',
  'Moins de distance ou sans charge'),
 ('squat', r'air squats?|(?<!\w)squats', 'Air squats', 1.5, False,
  ['Hanches : squat profond tenu 30 s', 'Chevilles : flexion genou au mur ×10/côté'],
  '2 × 10 air squats, amplitude complète',
  'Grosses séries possibles, mais garde un rythme que tu tiens.',
  'Amplitude réduite (squat sur box)'),
 ('du', r'double-unders?', 'Double-unders', 0.6, False,
  ['Mollets : rebonds légers 30 s'],
  '2 × 30 s de single-unders puis 3 × 10 double-unders',
  'Petites séries détendues ; si ça accroche, respire avant de relancer.',
  'Single-unders ×2 ou ×3'),
 ('rope', r'rope climbs?', 'Montées de corde', 25, False,
  ['Dorsaux : étirement suspendu 30 s'],
  '2 × 3 « pieds verrouillés » au bas de la corde + 1 montée complète',
  'Toujours avec les pieds, descends sans glisser les mains (brûlures).',
  'Rope pulls allongé ou montée partielle'),
 ('carry', r'farmers? carry|sandbag carry|sled pull|bear crawl', 'Portés / déplacements', 0.6, True,
  ['Hanches : world’s greatest stretch ×3/côté'],
  '1 × 20 m à la charge du WOD pour te mettre en route',
  'Pas courts et réguliers, pose la charge avant de lâcher.',
  'Charge plus légère'),
 ('row', r'(?:calorie )?row(?:ing)?\b', 'Rameur', 0.24, False, [], '', 'Tire un rythme stable (même allure à chaque tour).', 'Distance réduite'),
 ('bike', r'(?:calorie )?bike', 'Bike', 0.2, False, [], '', 'Allure stable, pas de sprint au départ.', 'Calories réduites'),
 ('run', r'(?<!\w)run|sprints?|shuttle', 'Course', 0.3, False,
  ['Chevilles : flexion genou au mur ×10/côté', 'Hanches : fente basse 30 s/côté'],
  '2 accélérations progressives de 50 m',
  'Cours à une allure qui te permet de repartir direct sur la suite : la course sert aussi à récupérer.',
  'Distance réduite ou rameur (même durée)'),
]
COMP = [(m[0], re.compile(m[1], re.I)) for m in M]
BY = {m[0]: m for m in M}

def dist_m(line):
    l = line.lower()
    m = re.search(r'(\d+(?:[.,]\d+)?)\s*-?\s*(miles?|k\b|km|kilometers?|meters?|m\b|yards?)', l)
    if not m:
        if re.search(r'\ba mile\b|1-mile|one mile', l): return 1609
        return None
    v = float(m.group(1).replace(',', '.')); u = m.group(2)
    if u.startswith('mile'): return v*1609
    if u in ('k','km') or u.startswith('kilo'): return v*1000
    if u.startswith('yard'): return v*0.91
    return v

def analyse(w):
    t = w['d']; tl = t.lower()
    lines = [x.strip() for x in t.split('\n') if x.strip()]
    rounds = 1
    m = re.search(r'(\d+)\s+rounds', tl)
    if m: rounds = int(m.group(1))
    amrap = bool(re.search(r'amrap|as many rounds|as many reps|max reps', tl))
    cap = None
    m = re.search(r'amrap\s*(\d+)|in\s+(\d+)\s+minutes|(\d+)\s*min', tl)
    if m: cap = int([g for g in m.groups() if g][0])
    scheme = None
    m = re.search(r'(\d+(?:-\d+){2,})', tl)
    if m: scheme = [int(x) for x in m.group(1).split('-')]
    found = []; secs = 0; parts = []
    for line in lines:
        ll = line.lower()
        if re.match(r'^(♀|♂)', ll): continue
        hit = None
        for k, rx in COMP:
            if rx.search(ll): hit = k; break
        if not hit:
            n = re.match(r'^(\d+)\s+[a-z]', ll)
            if n and 'round' not in ll and 'minute' not in ll: secs += int(n.group(1))*3*rounds
            continue
        if hit not in found: found.append(hit)
        mm = BY[hit]
        if hit in ('run', 'row', 'bike', 'carry'):
            dm = dist_m(ll)
            cal = re.search(r'(\d+)\s*-?\s*cal', ll)
            if cal: secs += int(cal.group(1))*4*rounds
            elif dm: secs += dm*mm[3]*rounds
            else: secs += 90*rounds
            continue
        n = re.match(r'^(\d+)', ll)
        reps = int(n.group(1)) if n else (sum(scheme) if scheme else 10)
        if len(parts) < 4 and not any(p[1]==hit for p in parts): parts.append(((int(n.group(1)) if n else (scheme[0] if scheme else 10)), hit))
        if n and scheme and int(n.group(1)) in scheme and len(lines) < 4: reps = sum(scheme)
        secs += reps*mm[3]*rounds
    tds = [int(x) for x in re.findall(r'(\d+)\s+minutes to complete', tl)]
    est = sum(tds)*60 if tds else cap*60 if (amrap and cap) else secs*1.25  # transitions et repos
    return found, est, amrap, cap, rounds, scheme, parts

def band(sec):
    mn = sec/60
    if mn < 8: return 'court', 'moins de 8 min', 'Intense et court : ça doit brûler. Ton échauffement doit être plus long que d’habitude et finir proche de l’allure du WOD.'
    if mn < 15: return 'moyen', '8 à 15 min', 'Effort soutenu : tu dois pouvoir garder la même allure du début à la fin.'
    if mn < 25: return 'moyen', '15 à 25 min', 'Effort long et régulier : la clé, c’est de ne pas partir trop vite.'
    if mn < 45: return 'long', '25 à 45 min', 'Endurance : gère tes séries et ton souffle, l’échauffement peut être plus court et plus doux.'
    return 'long', 'plus de 45 min', 'Très long : hydrate-toi avant, prévois ta stratégie de découpage et pars lentement.'

def plan(w):
    found, est, amrap, cap, rounds, scheme, parts = analyse(w)
    if not found: return None
    b, rng, stim = band(est)
    mono = next((k for k in found if k in ('row', 'bike', 'run')), None)
    cardio = {'row': 'rameur', 'bike': 'bike', 'run': 'course légère'}.get(mono, 'rameur ou bike')
    gym = [k for k in found if k not in ('row', 'bike', 'run', 'carry')]
    loaded = [k for k in gym if BY[k][4] and k != 'wb' and k != 'kbs']
    # Échauffement général
    gen_mv = []
    for k in gym:
        W={'pushup':'push-ups','squat':'air squats','burpee':'burpees','situp':'sit-ups','lunge':'fentes','boxjump':'step-ups sur box'}
        if k in W: gen_mv.append(W[k])
    base = ['10 air squats', '10 push-ups', '10 inchworms'] if not gen_mv else []
    circ = (gen_mv[:2] + base)[:3]
    circ = [c if re.match(r'^\d', c) else '8 ' + c for c in circ]
    gdur = '8 min' if b == 'court' else '6 min'
    general = f'{gdur} : 2 min de {cardio} facile, puis 2 tours de ' + ', '.join(circ) + ', 10 jumping jacks.'
    # Mobilité
    mob = []
    for k in found:
        for x in BY[k][5]:
            if x not in mob: mob.append(x)
    mob = mob[:4]
    # Préparation spécifique
    spec = []
    for k in found:
        if BY[k][6] and k not in ('row', 'bike'): spec.append({'m': BY[k][2], 't': BY[k][6]})
    if mono in ('row', 'bike'): spec.append({'m': BY[mono][2], 't': '2 × 30 s à l’allure visée dans le WOD'})
    spec = spec[:5]
    # Mise en route finale
    if amrap: sim = '1 tour à l’allure visée, puis 2-3 min de repos avant le départ.'
    elif scheme: sim = f'Une mini-version du WOD (environ 1/3 des reps de la première série) à l’allure de course, puis 2-3 min de repos.'
    elif rounds > 1: sim = '1/3 d’un tour à l’allure visée, puis 2-3 min de repos avant le départ.'
    else: sim = 'Quelques reps de chaque mouvement à l’allure visée, puis 2-3 min de repos avant le départ.'
    if parts:
        mini = ' + '.join(f"{min(10, max(2, round(r/3)))} {BY[k][2].lower()}" for r, k in parts)
        sim = f"{mini} {'tranquille' if b == 'long' else 'à l’allure visée'}, puis 2-3 min de repos avant le départ."
    if b == 'long': sim = sim.replace('à l’allure visée', 'tranquille')
    # Stratégie
    strat = []
    if amrap: strat.append('AMRAP : vise un tour régulier (même temps à chaque tour) plutôt qu’un départ rapide. Compte tes tours sur un tableau ou avec des jetons.')
    elif scheme: strat.append(f'Schéma {"-".join(map(str, scheme))} : la première série est la plus importante, découpe-la pour arriver frais sur la dernière, qui se fait d’une traite.')
    elif rounds > 1: strat.append(f'{rounds} tours : le premier doit te sembler facile. Note ton temps de tour et essaie de le tenir.')
    if 'partition' in w['d'].lower() and 'pull' in w['d'].lower() and 'squat' in w['d'].lower():
        strat.append('Découpage classique : 20 tours de 5 pull-ups, 10 push-ups, 15 squats (version « Cindy »). Les plus forts : 10 tours de 10-20-30.')
    if b == 'long': strat.append('Bois avant de commencer et prévois ta gourde à portée de main.')
    for k in found:
        if BY[k][7] and len(strat) < 5: strat.append(f'{BY[k][2]} : {BY[k][7][0].lower()+BY[k][7][1:]}')
    if 'vest' in w['d'].lower() or 'body armor' in w['d'].lower():
        strat.append('Gilet lesté : seulement si tu as déjà fait le WOD sans, et en surveillant ta technique.')
    # Adaptations
    scal = [{'m': BY[k][2], 't': BY[k][8]} for k in found if BY[k][8]][:6]
    return {'f': b, 'r': rng, 'st': stim, 'g': general, 'mob': mob, 'sp': spec, 'sim': sim, 'str': strat, 'sc': scal}

from overrides import O
from girls_story import INTRO, G, OBJ
from bench_open import BH, BT, open_story
ST={}
for _m in ('stories1','stories2','stories3','stories4'): ST.update(__import__(_m).S)
d = json.load(open(sys.argv[1]))
out = {}; miss = []
for c in ('girls', 'heroes', 'bench', 'open'):
    for w in d[c]:
        p = plan(w)
        o = O.get(c + ':' + w['n'])
        if p:
            n = w['n']
            if c == 'heroes' and n in ST: p['h'] = ST[n]
            if c == 'girls': p['h'] = (G[n] + ' ' if n in G else '') + INTRO
            if n in OBJ: p['obj'] = OBJ[n]
            if c == 'bench' and n in BH: p['h'] = BH[n]
            if c == 'bench' and n in BT: p['str'] = BT[n]; p['own'] = 1
            if c == 'open': p['h'] = open_story(w, d['open'])
        if p and o:
            p['r'] = o['r']; p['str'] = o['tips']; p['own'] = 1
            if o.get('sim'): p['sim'] = o['sim']
            p['sc'] = p['sc']
        if p: out[c + ':' + w['n']] = p
        else: miss.append(c + ':' + w['n'])
json.dump(out, open(sys.argv[2], 'w'), ensure_ascii=False, separators=(',', ':'))
print(len(out), 'plans ;', len(miss), 'sans mouvement reconnu :', miss[:20])
