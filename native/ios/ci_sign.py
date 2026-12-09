#!/usr/bin/env python3
"""Signature App Store pour la compilation GitHub (pas de Mac ni d'iPhone enregistré chez Apple).

  python3 ci_sign.py setup    crée un certificat de distribution temporaire + un profil App Store,
                              les installe sur le Mac de GitHub et écrit les réglages dans $GITHUB_ENV
  python3 ci_sign.py cleanup  révoque le certificat temporaire et supprime le profil

Les applis déjà envoyées à Apple ne sont pas touchées par la révocation (Apple les re-signe).
Variables : ASC_KEY_ID, ASC_ISSUER_ID, fichier ~/.appstoreconnect/private_keys/AuthKey_<id>.p8
"""
import base64, json, os, subprocess, sys, time, urllib.request, uuid
import jwt

BUNDLE = 'fr.crossfitsamarobriva.app'
API = 'https://api.appstoreconnect.apple.com/v1'
TMP = os.environ.get('RUNNER_TEMP', '/tmp')
STATE = os.path.join(TMP, 'cfsb-sign.json')


def token():
    kid, iss = os.environ['ASC_KEY_ID'], os.environ['ASC_ISSUER_ID']
    key = open(os.path.expanduser(f'~/.appstoreconnect/private_keys/AuthKey_{kid}.p8')).read()
    now = int(time.time())
    return jwt.encode({'iss': iss, 'iat': now, 'exp': now + 900, 'aud': 'appstoreconnect-v1'}, key,
                      algorithm='ES256', headers={'kid': kid})


def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method,
                                 data=json.dumps(body).encode() if body is not None else None,
                                 headers={'Authorization': 'Bearer ' + token(), 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req) as r:
            txt = r.read()
            return json.loads(txt) if txt else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode()[:800]
        raise SystemExit(f'Apple API {method} {path} -> {e.code}: {msg}')


def sh(*a, **k):
    print('+', ' '.join(a))
    return subprocess.run(a, check=True, **k)


def setup():
    # 1. Clé + demande de certificat
    keyf, csrf = os.path.join(TMP, 'dist.key'), os.path.join(TMP, 'dist.csr')
    sh('openssl', 'genrsa', '-out', keyf, '2048')
    sh('openssl', 'req', '-new', '-key', keyf, '-out', csrf, '-subj', '/CN=CFSB CI/O=SB FIT TRAINERS/C=FR')
    csr = open(csrf).read()
    # 2. Certificat de distribution
    c = call('POST', '/certificates', {'data': {'type': 'certificates', 'attributes': {
        'certificateType': 'DISTRIBUTION', 'csrContent': csr}}})['data']
    cert_id = c['id']
    state = {'cert': cert_id}
    json.dump(state, open(STATE, 'w'))
    der = os.path.join(TMP, 'dist.cer')
    open(der, 'wb').write(base64.b64decode(c['attributes']['certificateContent']))
    print('Certificat créé :', cert_id, c['attributes'].get('name'))
    # 3. Trousseau temporaire avec la clé et le certificat
    pem, p12 = os.path.join(TMP, 'dist.pem'), os.path.join(TMP, 'dist.p12')
    sh('openssl', 'x509', '-inform', 'DER', '-in', der, '-out', pem)
    pw = uuid.uuid4().hex
    args = ['openssl', 'pkcs12', '-export', '-inkey', keyf, '-in', pem, '-out', p12, '-passout', 'pass:' + pw]
    if subprocess.run(args[:2] + ['-legacy'] + args[2:]).returncode != 0:
        sh(*args)  # LibreSSL (macOS) : pas d'option -legacy, format déjà compatible
    kc = os.path.join(TMP, 'cfsb.keychain-db')
    sh('security', 'create-keychain', '-p', pw, kc)
    sh('security', 'set-keychain-settings', '-lut', '21600', kc)
    sh('security', 'unlock-keychain', '-p', pw, kc)
    sh('security', 'import', p12, '-P', pw, '-A', '-t', 'cert', '-f', 'pkcs12', '-k', kc)
    sh('security', 'set-key-partition-list', '-S', 'apple-tool:,apple:,codesign:', '-s', '-k', pw, kc, stdout=subprocess.DEVNULL)
    cur = subprocess.run(['security', 'list-keychains', '-d', 'user'], capture_output=True, text=True).stdout.split()
    sh('security', 'list-keychains', '-d', 'user', '-s', kc, *[x.strip('"') for x in cur])
    # 4. Identifiant de l'appli + capacité notifications
    b = call('GET', f'/bundleIds?filter[identifier]={BUNDLE}&limit=5')['data']
    b = [x for x in b if x['attributes']['identifier'] == BUNDLE][0]
    caps = call('GET', f"/bundleIds/{b['id']}/bundleIdCapabilities")['data']
    if not any(x['attributes'].get('capabilityType') == 'PUSH_NOTIFICATIONS' for x in caps):
        call('POST', '/bundleIdCapabilities', {'data': {'type': 'bundleIdCapabilities',
             'attributes': {'capabilityType': 'PUSH_NOTIFICATIONS'},
             'relationships': {'bundleId': {'data': {'type': 'bundleIds', 'id': b['id']}}}}})
        print('Capacité notifications ajoutée à', BUNDLE)
    # 5. Profil App Store
    name = 'CFSB CI ' + time.strftime('%Y%m%d-%H%M%S')
    p = call('POST', '/profiles', {'data': {'type': 'profiles', 'attributes': {'name': name, 'profileType': 'IOS_APP_STORE'},
             'relationships': {'bundleId': {'data': {'type': 'bundleIds', 'id': b['id']}},
                               'certificates': {'data': [{'type': 'certificates', 'id': cert_id}]}}}})['data']
    state['profile'] = p['id']
    json.dump(state, open(STATE, 'w'))
    content = base64.b64decode(p['attributes']['profileContent'])
    puuid = p['attributes']['uuid']
    for d in ('~/Library/MobileDevice/Provisioning Profiles', '~/Library/Developer/Xcode/UserData/Provisioning Profiles'):
        d = os.path.expanduser(d)
        os.makedirs(d, exist_ok=True)
        open(os.path.join(d, puuid + '.mobileprovision'), 'wb').write(content)
    print('Profil créé :', name, puuid)
    with open(os.environ.get('GITHUB_ENV', os.devnull), 'a') as f:
        f.write(f'CFSB_PROFILE={name}\nCFSB_PROFILE_UUID={puuid}\nCFSB_KEYCHAIN={kc}\n')
    # 6. Réglages d'export
    exp = f'''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>teamID</key><string>554Y5RRRSR</string>
<key>signingStyle</key><string>manual</string>
<key>signingCertificate</key><string>Apple Distribution</string>
<key>provisioningProfiles</key><dict><key>{BUNDLE}</key><string>{name}</string></dict>
<key>uploadSymbols</key><true/>
<key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>'''
    open(os.path.join(TMP, 'ExportOptions.plist'), 'w').write(exp)


def cleanup():
    if not os.path.exists(STATE):
        return
    st = json.load(open(STATE))
    for kind, key in (('profiles', 'profile'), ('certificates', 'cert')):
        if st.get(key):
            try:
                call('DELETE', f'/{kind}/{st[key]}')
                print('Supprimé :', kind, st[key])
            except SystemExit as e:
                print('Nettoyage impossible :', e)


if __name__ == '__main__':
    {'setup': setup, 'cleanup': cleanup}[sys.argv[1]]()
