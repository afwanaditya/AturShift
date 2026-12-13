// Service worker AturShift.
// - Semua GET same-origin (navigasi, main.dart.js, flutter_bootstrap.js,
//   face.js, aset): network-first. Ambil dari jaringan, simpan salinannya,
//   dan pakai cache hanya bila jaringan gagal (offline).
// - Permintaan ke domain lain (Supabase, Google Fonts, jsDelivr) tidak disentuh.

const CACHE = 'aturshift-v3';
// Path relatif terhadap lokasi sw.js (/app/), bukan root domain.
const CORE = [
  './',
  'index.html',
  'manifest.json',
  'favicon.png',
  'icons/Icon-192.png',
  'icons/Icon-512.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE).then((cache) => cache.addAll(CORE)).then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;

  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;

  const isNavigation = req.mode === 'navigate';

  event.respondWith(
    fetch(req)
      .then((res) => {
        if (res && res.ok) {
          const copy = res.clone();
          // Halaman disimpan sebagai index.html di /app/ (relatif terhadap scope),
          // karena semua rute SPA diarahkan ke /app/index.html.
          caches.open(CACHE).then((cache) => cache.put(isNavigation ? 'index.html' : req, copy));
        }
        return res;
      })
      .catch(() =>
        caches.match(isNavigation ? 'index.html' : req).then(
          (cached) => cached || Response.error()
        )
      )
  );
});
