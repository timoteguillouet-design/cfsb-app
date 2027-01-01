#!/usr/bin/env python3
"""Soumet une version iOS à la validation Apple via l'API App Store Connect (sans se connecter au site).
Usage : python3 asc_submit.py 1.2.0 105 "Texte des nouveautés"
Variables : ASC_KEY_ID, ASC_ISSUER_ID, fichier ~/.appstoreconnect/private_keys/AuthKey_<id>.p8"""
import json, os, sys, time, urllib.request, urllib.error
import jwt
APP = '6845016466'
API = 'https://api.appstoreconnect.apple.com/v1'
VER, BUILD, NOTES = sys.argv[1], sys.argv[2], sys.argv[3]

def tok():
    k = open(os.path.expanduser('~/.appstoreconnect/private_keys/AuthKey_%s.p8' % os.environ['ASC_KEY_ID'])).read()
    return jwt.encode({'iss': os.environ['ASC_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 1000,
                       'aud': 'appstoreconnect-v1'}, k, algorithm='ES256', headers={'kid': os.environ['ASC_KEY_ID']})

def call(method, path, body=None):
    url = path if path.startswith('http') else API + path
    r = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None,
                               headers={'Authorization': 'Bearer ' + tok(), 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(r) as f:
            t = f.read()
            return json.loads(t) if t else {}
    except urllib.error.HTTPError as e:
        print('ERREUR', method, path, e.code, e.read()[:1500].decode(errors='ignore'))
        raise

# 1. le build
b = None
for _ in range(30):
    d = call('GET', f'/builds?filter[app]={APP}&filter[version]={BUILD}&filter[preReleaseVersion.version]={VER}&limit=5')['data']
    if d and d[0]['attributes'].get('processingState') == 'VALID':
        b = d[0]; break
    print('build pas encore prêt :', d and d[0]['attributes'].get('processingState')); time.sleep(30)
if not b: sys.exit('Build introuvable ou pas prêt')
print('Build', BUILD, 'OK', b['id'])

# 2. la version (crée si besoin)
vs = call('GET', f'/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=20')['data']
v = next((x for x in vs if x['attributes']['versionString'] == VER), None)
prev = next((x for x in vs if x['attributes']['appStoreState'] in ('READY_FOR_SALE', 'READY_FOR_DISTRIBUTION')), None)
if not v:
    v = call('POST', '/appStoreVersions', {'data': {'type': 'appStoreVersions',
        'attributes': {'platform': 'IOS', 'versionString': VER, 'releaseType': 'AFTER_APPROVAL'},
        'relationships': {'app': {'data': {'type': 'apps', 'id': APP}}}}})['data']
    print('Version créée', VER)
else:
    print('Version existante', VER, v['attributes']['appStoreState'])
vid = v['id']

# 3. rattacher le build
call('PATCH', f'/appStoreVersions/{vid}/relationships/build', {'data': {'type': 'builds', 'id': b['id']}})
print('Build rattaché')

# 4. nouveautés (toutes les langues de la fiche)
for loc in call('GET', f'/appStoreVersions/{vid}/appStoreVersionLocalizations')['data']:
    call('PATCH', f"/appStoreVersionLocalizations/{loc['id']}", {'data': {'type': 'appStoreVersionLocalizations', 'id': loc['id'], 'attributes': {'whatsNew': NOTES}}})
    print('Nouveautés :', loc['attributes']['locale'])

# 5. infos pour le vérificateur (copiées de la version en ligne si absentes)
try:
    rd = call('GET', f'/appStoreVersions/{vid}/appStoreReviewDetail').get('data')
except Exception:
    rd = None
if not rd and prev:
    old = call('GET', f"/appStoreVersions/{prev['id']}/appStoreReviewDetail").get('data')
    if old:
        keep = {k: old['attributes'].get(k) for k in ('contactFirstName', 'contactLastName', 'contactPhone', 'contactEmail',
                'demoAccountName', 'demoAccountPassword', 'demoAccountRequired', 'notes')}
        keep = {k: v2 for k, v2 in keep.items() if v2 is not None}
        call('POST', '/appStoreReviewDetails', {'data': {'type': 'appStoreReviewDetails', 'attributes': keep,
             'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
        print('Infos vérificateur copiées de la version', prev['attributes']['versionString'])
else:
    print('Infos vérificateur déjà présentes' if rd else 'ATTENTION : pas d’infos vérificateur')

# 6. envoi en validation
subs = call('GET', f'/reviewSubmissions?filter[app]={APP}&filter[platform]=IOS&filter[state]=READY_FOR_REVIEW')['data']
sub = subs[0] if subs else call('POST', '/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'},
        'relationships': {'app': {'data': {'type': 'apps', 'id': APP}}}}})['data']
try:
    call('POST', '/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems',
         'relationships': {'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': sub['id']}},
                           'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
except urllib.error.HTTPError:
    print('(élément déjà dans la soumission ?)')
r = call('PATCH', f"/reviewSubmissions/{sub['id']}", {'data': {'type': 'reviewSubmissions', 'id': sub['id'], 'attributes': {'submitted': True}}})
print('SOUMIS À APPLE :', r['data']['attributes'].get('state'))
