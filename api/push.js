// CFSB · envoi des notifications push
// Appelée uniquement par la base Supabase (déclencheur), avec le secret partagé PUSH_SECRET.
// Variables à créer dans Vercel > Settings > Environment Variables :
//   VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, PUSH_SECRET
//   + pour l'appli iPhone : APNS_KEY (contenu du fichier .p8), APNS_KEY_ID (10 caractères)
const webpush = require('web-push');
const http2 = require('http2');
const crypto = require('crypto');

// ---------- Apple (appli iPhone) ----------
const APNS_TOPIC = 'fr.crossfitsamarobriva.app';
let apnsJwt = null, apnsJwtAt = 0;
function apnsToken() {
  const key = String(process.env.APNS_KEY || '').replace(/\\n/g, '\n').trim();
  const kid = String(process.env.APNS_KEY_ID || '').trim(), team = String(process.env.APNS_TEAM_ID || '554Y5RRRSR').trim();
  if (!key || !kid) return null;
  if (apnsJwt && Date.now() - apnsJwtAt < 40 * 60e3) return apnsJwt;
  const b = o => Buffer.from(JSON.stringify(o)).toString('base64url');
  const head = b({ alg: 'ES256', kid }) + '.' + b({ iss: team, iat: Math.floor(Date.now() / 1000) });
  const sig = crypto.sign('sha256', Buffer.from(head), { key, dsaEncoding: 'ieee-p1363' }).toString('base64url');
  apnsJwt = head + '.' + sig; apnsJwtAt = Date.now();
  return apnsJwt;
}
async function sendApns(tokens, msg) {
  const jwt = apnsToken();
  if (!jwt || !tokens.length) return { sent: 0, gone: [] };
  const client = http2.connect('https://api.push.apple.com');
  client.on('error', () => {});
  const body = JSON.stringify({ aps: { alert: { title: msg.title, body: msg.body }, sound: 'default', 'thread-id': msg.tag.slice(0, 60) }, url: msg.url });
  let sent = 0; const gone = [];
  await Promise.all(tokens.map(t => new Promise(done => {
    const r = client.request({ ':method': 'POST', ':path': '/3/device/' + t, authorization: 'bearer ' + jwt, 'apns-topic': APNS_TOPIC, 'apns-push-type': 'alert', 'apns-priority': '10', 'apns-expiration': String(Math.floor(Date.now() / 1000) + 86400), 'content-type': 'application/json' });
    let st = 0, out = '';
    r.on('response', h => { st = h[':status']; });
    r.on('data', d => { out += d; });
    r.on('end', () => { if (st === 200) sent++; else if (st === 410 || /BadDeviceToken|Unregistered/.test(out)) gone.push('apns:' + t); else console.warn('apns', st, out.slice(0, 120)); done(); });
    r.on('error', () => done());
    r.setTimeout(10000, () => { r.close(); done(); });
    r.end(body);
  })));
  client.close();
  return { sent, gone };
}

module.exports = async (req, res) => {
  if (req.method !== 'POST') return res.status(405).json({ error: 'POST seulement' });
  const secret = process.env.PUSH_SECRET;
  if (!secret || req.headers['x-push-secret'] !== secret) return res.status(401).json({ error: 'non autorisé' });
  // Nettoie les petites erreurs de copier-coller (espaces, retours à la ligne, guillemets, « = » final)
  const clean = v => String(v || '').replace(/^\s*[A-Z_]+\s*=\s*/, '').replace(/[\s"'`]/g, '').replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');
  const pub = clean(process.env.VAPID_PUBLIC_KEY), priv = clean(process.env.VAPID_PRIVATE_KEY);
  let webOk = !!(pub && priv);
  try { if (webOk) webpush.setVapidDetails('mailto:crossfitsamarobriva@gmail.com', pub, priv); }
  catch (e) { webOk = false; console.warn('VAPID', String(e.message).slice(0, 120)); }

  let body = req.body;
  if (typeof body === 'string') { try { body = JSON.parse(body); } catch (e) { body = {}; } }
  const subs = Array.isArray(body && body.subs) ? body.subs.slice(0, 2000) : [];
  const msg = {
    title: String(body.title || 'CFSB').slice(0, 80),
    body: String(body.body || '').slice(0, 240),
    url: String(body.url || '/').slice(0, 200),
    // Chaque commentaire a sa propre notification (sinon l'iPhone remplace la précédente sans prévenir)
    tag: (String(body.tag || 'cfsb').slice(0, 44)) + (String(body.tag || '').startsWith('com-') ? '-' + Date.now().toString(36) : '')
  };
  const payload = JSON.stringify(msg);
  const apnsTok = [...new Set(subs.filter(s => s && /^apns:[0-9a-fA-F]{32,200}$/.test(s.endpoint || '')).map(s => s.endpoint.slice(5)))];

  const gone = [];
  let sent = 0;
  const ap = apnsTok.length ? sendApns(apnsTok, msg).catch(e => { console.warn('apns', e && e.message); return { sent: 0, gone: [] }; }) : null;
  await Promise.all(subs.map(async s => {
    if (!webOk || !s || !s.endpoint || !s.keys) return;
    try { await webpush.sendNotification({ endpoint: s.endpoint, keys: s.keys }, payload, { TTL: 86400 }); sent++; }
    catch (e) { if (e && (e.statusCode === 404 || e.statusCode === 410)) gone.push(s.endpoint); }
  }));
  if (ap) { const a = await ap; sent += a.sent; gone.push(...a.gone); }
  res.status(200).json({ sent, gone });
};
