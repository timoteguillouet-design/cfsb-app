// CFSB · envoi des notifications push
// Appelée uniquement par la base Supabase (déclencheur), avec le secret partagé PUSH_SECRET.
// Variables à créer dans Vercel > Settings > Environment Variables :
//   VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, PUSH_SECRET
const webpush = require('web-push');

module.exports = async (req, res) => {
  if (req.method !== 'POST') return res.status(405).json({ error: 'POST seulement' });
  const secret = process.env.PUSH_SECRET;
  if (!secret || req.headers['x-push-secret'] !== secret) return res.status(401).json({ error: 'non autorisé' });
  // Nettoie les petites erreurs de copier-coller (espaces, retours à la ligne, guillemets, « = » final)
  const clean = v => String(v || '').replace(/^\s*[A-Z_]+\s*=\s*/, '').replace(/[\s"'`]/g, '').replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');
  const pub = clean(process.env.VAPID_PUBLIC_KEY), priv = clean(process.env.VAPID_PRIVATE_KEY);
  if (!pub || !priv) return res.status(500).json({ error: 'clés VAPID manquantes' });
  try { webpush.setVapidDetails('mailto:crossfitsamarobriva@gmail.com', pub, priv); }
  catch (e) { return res.status(500).json({ error: 'clé VAPID invalide', detail: String(e.message).slice(0, 120), privLen: priv.length }); }

  let body = req.body;
  if (typeof body === 'string') { try { body = JSON.parse(body); } catch (e) { body = {}; } }
  const subs = Array.isArray(body && body.subs) ? body.subs.slice(0, 2000) : [];
  const payload = JSON.stringify({
    title: String(body.title || 'CFSB').slice(0, 80),
    body: String(body.body || '').slice(0, 240),
    url: String(body.url || '/').slice(0, 200),
    // Chaque commentaire a sa propre notification (sinon l'iPhone remplace la précédente sans prévenir)
    tag: (String(body.tag || 'cfsb').slice(0, 44)) + (String(body.tag || '').startsWith('com-') ? '-' + Date.now().toString(36) : '')
  });

  const gone = [];
  let sent = 0;
  await Promise.all(subs.map(async s => {
    if (!s || !s.endpoint || !s.keys) return;
    try { await webpush.sendNotification({ endpoint: s.endpoint, keys: s.keys }, payload, { TTL: 86400 }); sent++; }
    catch (e) { if (e && (e.statusCode === 404 || e.statusCode === 410)) gone.push(s.endpoint); }
  }));
  res.status(200).json({ sent, gone });
};
