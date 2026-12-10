/* krisa touch: офлайн-кэш. */
const V = 'krisa-touch-1';
const SHELL = ['./', 'index.html', 'manifest.webmanifest',
  '../favicon.png', '../vt323.ttf', '../manrope.ttf', '../unbounded.ttf',
  '../icon-180.png', '../icon-192.png', '../icon-512.png', '../icon-maskable-512.png'];
self.addEventListener('install', e => e.waitUntil(
  caches.open(V).then(c => Promise.all(SHELL.map(u => c.add(u).catch(() => {})))).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(
  caches.keys().then(ks => Promise.all(ks.filter(k => k.startsWith('krisa-touch-') && k !== V).map(k => caches.delete(k)))).then(() => self.clients.claim())));
self.addEventListener('fetch', e => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET' || u.origin !== location.origin) return;
  e.respondWith(caches.match(e.request, { ignoreSearch: true }).then(hit => hit || fetch(e.request)));
});
