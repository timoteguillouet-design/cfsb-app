import difflib, re
BH = {
'Fight Gone Bad': "Créé par Greg Glassman pour préparer le combattant de MMA B.J. Penn. Les 3 tours de 5 minutes reproduisent la durée des rounds en combat, et le nom vient de la réaction de Penn : c’était comme « un combat qui tourne mal ». Il est devenu l’un des benchmarks les plus connus et sert chaque année à des collectes de fonds (« Fight Gone Bad » caritatif).",
'Filthy Fifty': "L’un des « chippers » les plus célèbres de CrossFit : 10 mouvements de 50 reps à enchaîner. On y « grignote » le travail mouvement après mouvement, d’où le nom de chipper.",
'Nasty Girls': "Devenu célèbre grâce à une vidéo de 2005 où trois des premières athlètes et coachs de la box CrossFit d’origine à Santa Cruz (Annie Sakamoto, Eva Twardokens et Nicole Carroll) l’enchaînent. Cette vidéo a fait découvrir CrossFit à des milliers de personnes.",
'Nasty Girls V2': "Version plus lourde et plus technique de « Nasty Girls » : pistols à la place des squats et hang power cleans beaucoup plus lourds.",
'The Chief': "Un benchmark en intervalles : 5 AMRAP de 3 minutes séparés d’1 minute de repos. Il apprend à repartir fort après chaque repos.",
'CrossFit Total': "Créé par l’entraîneur de force Mark Rippetoe pour mesurer la force de base avec trois mouvements fondamentaux : squat, développé militaire et soulevé de terre.",
'Tabata This!': "Basé sur le protocole du Pr Izumi Tabata, chercheur japonais qui a montré dans les années 1990 l’efficacité de 8 intervalles de 20 s d’effort et 10 s de repos.",
'Heavy Grace': "La version lourde de Grace (30 clean & jerks), réservée aux athlètes solides : le même WOD, mais un vrai test de force-endurance.",
'King Kong': "L’un des benchmarks les plus lourds et les plus techniques : un deadlift très lourd, des muscle-ups, des squat cleans lourds et des HSPU, 3 fois.",
'The Bear': "Inspiré du célèbre « Bear complex » des salles de force : 7 enchaînements sans jamais poser la barre, sur 5 tours. Le score est la charge.",
}
BT = {
'Fight Gone Bad': ['Le score est le total des reps sur les 3 tours : vise des tours réguliers (pas de premier tour à 120 % puis 70 %).',
  'Transitions express : chaque seconde de déplacement est une seconde sans reps.', 'Le rameur compte en calories : c’est souvent là qu’on « récupère » trop ; garde une allure franche.',
  'Les push presses et les wall-balls sont les stations les plus coûteuses : choisis la charge qui te permet de tenir toute la minute.'],
'Filthy Fifty': ['Découpe chaque mouvement en séries de 10-25 dès le départ.', 'Les wall-balls et les burpees arrivent à la fin : garde des jambes.',
  'Back extensions et knees-to-elbows : attention aux courbatures si tu n’en fais pas souvent.', 'Vise 25-35 min selon ton niveau ; adapte le volume (Filthy 30) si besoin.'],
'The Chief': ['Chaque cycle de 3 min doit te coûter la même chose : ne grille pas le premier.', 'Power cleans en singles rapides ou petites séries touch and go.',
  'Les 9 squats servent de transition : enchaîne direct sur les cleans.', 'Pendant la minute de repos : respire, marche, prépare ta barre.'],
'CrossFit Total': ['3 essais par mouvement : un essai « sûr », un essai à ton record, un dernier essai si ça passe.', 'Échauffement progressif sur chaque mouvement (barre vide → 50 % → 70 % → 85 %).',
  'Repos de 3-5 min entre les essais.', 'Toujours un pareur et des sécurités au squat.'],
'Tabata This!': ['Le score est l’intervalle le plus faible de chaque station : la régularité compte plus que le premier intervalle.', 'Vise le même nombre de reps sur les 8 intervalles.',
  'Prépare tout le matériel pour enchaîner les stations sans perdre de temps.'],
'King Kong': ['Singles propres et sûrs sur le deadlift et les cleans : la charge est très lourde.', 'Muscle-ups et HSPU sans échec.',
  'Adapte la charge sans hésiter : le WOD reste dur même à 70 %.'],
'The Bear': ['Chaque complexe = power clean, front squat, push press, back squat, push press, sans poser la barre.', 'Commence léger : 5 tours de 7, c’est long.',
  'Monte la charge à chaque tour si tout passe proprement.', 'Le score est la charge du dernier tour réussi.'],
'Nasty Girls': ['50 squats en grosses séries, muscle-ups en petites séries, hang power cleans en touch and go.', 'Les muscle-ups sont le facteur limitant : jamais à l’échec.', 'Tours réguliers.'],
'Nasty Girls V2': ['Pistols : alterne les jambes, tiens un montant si besoin.', 'Hang power cleans lourds : singles ou petites séries.', 'Muscle-ups sans échec.'],
'Heavy Grace': ['Singles uniquement, un toutes les 10-15 s.', 'Placement identique à chaque rep : pieds, prise, dos.', 'Adapte la charge pour garder la qualité.'],
}
OPEN_INTRO = "L’Open est la première étape des CrossFit Games, organisée chaque année depuis 2011 et ouverte à tous, partout dans le monde : chaque semaine, un nouveau WOD est dévoilé et des centaines de milliers d’athlètes le font dans leur box."
def norm(t):
    t = t.lower(); t = re.sub(r'\(.*?\)', '', t); return re.sub(r'[^a-z0-9]+', ' ', t)
def open_story(w, allw):
    y, n = w.get('y'), w['n']
    s = f"Épreuve {n} de l’Open {y}."
    if n == '11.1': s = "Le tout premier WOD de l’histoire de l’Open, en 2011."
    reps = []
    for x in allw:
        if x is w or x.get('y') == y: continue
        if {w['n'], x['n']} in ({'22.2','18.2'}, {'13.5','12.5'}, {'13.5','11.6'}, {'13.5','18.5'}): continue
        ex = re.findall(r'reprise de (\d+\.\d+\w?)', w['d'].lower() + ' ' + x['d'].lower())
        if difflib.SequenceMatcher(None, norm(w['d']), norm(x['d'])).ratio() > 0.8 or (x['n'].lower() in re.findall(r'reprise de (\d+\.\d+\w?)', w['d'].lower())) or (w['n'].lower() in re.findall(r'reprise de (\d+\.\d+\w?)', x['d'].lower())): reps.append(x)
    old = [x for x in reps if x['y'] < y]; new = [x for x in reps if x['y'] > y]
    if old: s += f" C’est une reprise de {', '.join(x['n'] for x in old)} : de quoi mesurer tes progrès des années après."
    if new: s += f" Il a été repris plus tard en {', '.join(x['n'] for x in new)}."
    return s + ' ' + OPEN_INTRO
