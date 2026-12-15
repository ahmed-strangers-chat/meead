/* ميعاد — service worker بسيط: يخلي الموقع قابل للتثبيت ويشتغل من الكاش لو النت قطع.
   صفحات التنقل دايمًا بتيجي من الشبكة الأول، فالتحديثات بتوصل عادي. */
const CACHE = 'meead-v1';
const SHELL = [
  '/meead/',
  '/meead/index.html',
  '/meead/manifest.webmanifest',
  '/meead/icon-192.png',
  '/meead/icon-512.png',
  '/meead/icon-maskable-512.png',
  '/meead/apple-touch-icon.png'
];

self.addEventListener('install', function (e) {
  e.waitUntil(
    caches.open(CACHE).then(function (c) { return c.addAll(SHELL); }).then(function () { return self.skipWaiting(); })
  );
});

self.addEventListener('activate', function (e) {
  e.waitUntil(
    caches.keys()
      .then(function (keys) { return Promise.all(keys.filter(function (k) { return k !== CACHE; }).map(function (k) { return caches.delete(k); })); })
      .then(function () { return self.clients.claim(); })
  );
});

self.addEventListener('fetch', function (e) {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;

  if (req.mode === 'navigate') {
    e.respondWith(
      fetch(req).then(function (res) {
        const copy = res.clone();
        caches.open(CACHE).then(function (c) { c.put('/meead/index.html', copy); });
        return res;
      }).catch(function () { return caches.match('/meead/index.html'); })
    );
    return;
  }

  e.respondWith(caches.match(req).then(function (hit) { return hit || fetch(req); }));
});
