// CFSB · cherche une vidéo YouTube courte pour un mouvement qui n'est pas dans notre répertoire.
// GET /api/ytfind?q=crossfit worm deadlift  →  { id, title }
// Résultat mis en cache 30 jours par Vercel (même requête = même vidéo).
module.exports = async (req, res) => {
  const q = String((req.query && req.query.q) || '').slice(0, 120).trim();
  if (!q) { res.status(400).json({ error: 'q manquant' }); return; }
  try {
    // sp=EgIYAQ%3D%3D : vidéos de moins de 4 minutes
    const url = 'https://www.youtube.com/results?hl=fr&gl=FR&sp=EgIYAQ%253D%253D&search_query=' + encodeURIComponent(q);
    const r = await fetch(url, { headers: { 'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124 Safari/537.36', 'Accept-Language': 'fr-FR,fr;q=0.9,en;q=0.8', Cookie: 'CONSENT=YES+1' } });
    const html = await r.text();
    const out = [];
    const re = /"videoRenderer":\{"videoId":"([\w-]{11})"[\s\S]{0,1500}?"title":\{"runs":\[\{"text":"((?:[^"\\]|\\.)*)"/g;
    let m;
    while ((m = re.exec(html)) && out.length < 5) { if (!out.find(x => x.id === m[1])) out.push({ id: m[1], title: JSON.parse('"' + m[2] + '"') }); }
    if (!out.length) { const m2 = html.match(/"videoId":"([\w-]{11})"/); if (m2) out.push({ id: m2[1], title: '' }); }
    res.setHeader('Cache-Control', out.length ? 'public, s-maxage=2592000, max-age=86400' : 'public, s-maxage=3600');
    res.status(200).json(out.length ? Object.assign({ q }, out[0], { alt: out.slice(1) }) : { q, id: null });
  } catch (e) {
    res.setHeader('Cache-Control', 'no-store');
    res.status(200).json({ q, id: null, error: String(e && e.message || e).slice(0, 100) });
  }
};
