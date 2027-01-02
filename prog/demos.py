# Démos vidéo de l'écran TV pour la programmation à venir.
# Pour chaque mouvement programmé qui n'a ni vidéo tournée chez nous ni démo CrossFit connue de l'appli,
# cherche une vidéo YouTube courte (via /api/ytfind) et l'écrit dans demos.json (racine du dépôt).
# À lancer depuis la racine du dépôt, après python3 prog/make.py :  python3 prog/demos.py
# Prérequis : pip install --break-system-packages playwright && python3 -m playwright install chromium
import json, datetime, urllib.parse, urllib.request, os
from playwright.sync_api import sync_playwright

SITE = 'https://app.crossfit-samarobriva.fr'
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
P = json.load(open(os.path.join(ROOT, 'prog.json')))['wods']
today = datetime.date.today().isoformat()
texts = []
for d, w in sorted(P.items()):
    if d < today or not w:
        continue
    ws = w if isinstance(w, list) else [w]
    for x in ws:
        for m in [x] + list(x.get('more') or []):
            for p in m.get('parts', []):
                if p.get('n') == 'WOD':
                    texts.append((d, p['t']))

with sync_playwright() as pw:
    b = pw.chromium.launch()
    pg = b.new_page()
    pg.goto(SITE + '/?demos=' + today, wait_until='load')
    pg.wait_for_function('typeof window.wodMoves==="function"', timeout=60000)
    res = pg.evaluate('T=>T.map(([d,t])=>[d,wodMoves(t)])', texts)
    b.close()

path = os.path.join(ROOT, 'demos.json')
try:
    D = json.load(open(path))
except Exception:
    D = {}
new, fail = [], []
for d, mv in res:
    for x in mv:
        if not x.get('miss') or x['k'] in D:
            continue
        try:
            j = json.load(urllib.request.urlopen(SITE + '/api/ytfind?q=' + urllib.parse.quote(x['q']), timeout=30))
        except Exception as e:
            fail.append(x['k']); continue
        if j.get('id'):
            D[x['k']] = {'id': j['id'], 'title': j.get('title', ''), 'q': x['q'], 'd': d}
            new.append((d, x['k'], j.get('title', '')))
        else:
            fail.append(x['k'])
json.dump(D, open(path, 'w'), ensure_ascii=False, indent=1)
print(len(D), 'mouvements dans demos.json,', len(new), 'nouveaux')
for n in new:
    print('  +', n[0], n[1], '→', n[2])
if fail:
    print('  sans vidéo trouvée (relancer plus tard) :', ', '.join(sorted(set(fail))))
