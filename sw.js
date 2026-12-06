/* CFSB · service worker
   - Images et vidéos-aperçus gardées en cache : l'appli s'ouvre plus vite à la box (4G).
   - Pages et scripts toujours pris en ligne d'abord : jamais de vieille version après une mise à jour.
   - Notifications push (commentaires sur ton score, nouveaux événements). */
const IMG = 'cfsb-img-v1';

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', e => {
  e.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.filter(k => k.startsWith('cfsb-') && k !== IMG).map(k => caches.delete(k)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', e => {
  const r = e.request;
  if (r.method !== 'GET') return;
  const u = new URL(r.url);
  if (u.origin !== self.location.origin) return;            // Supabase, YouTube… : jamais en cache
  if (/\.(jpe?g|png|webp|gif|svg|woff2?)$/i.test(u.pathname)) {
    // Images : cache d'abord, mise à jour en arrière-plan
    e.respondWith((async () => {
      const c = await caches.open(IMG), hit = await c.match(r);
      const net = fetch(r).then(res => { if (res.ok) c.put(r, res.clone()); return res; }).catch(() => hit);
      return hit || net;
    })());
  }
  // Le reste (index.html, scripts) : comportement normal du navigateur, toujours à jour
});

self.addEventListener('push', e => {
  let d = {};
  try { d = e.data ? e.data.json() : {}; } catch (x) { d = { body: e.data && e.data.text() }; }
  e.waitUntil(self.registration.showNotification(d.title || 'CFSB', {
    body: d.body || '', tag: d.tag || 'cfsb', renotify: true,
    icon: 'icon-180.png?v=2', badge: 'icon-180.png?v=2', data: { url: d.url || '/' }
  }));
});

self.addEventListener('notificationclick', e => {
  e.notification.close();
  const url = new URL((e.notification.data && e.notification.data.url) || '/', self.location.origin).href;
  e.waitUntil((async () => {
    const all = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    for (const c of all) { if ('focus' in c) { await c.navigate(url).catch(() => {}); return c.focus(); } }
    return self.clients.openWindow(url);
  })());
});
