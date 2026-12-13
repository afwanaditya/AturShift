// Service worker "kill switch" untuk root ("/").
//
// Versi lama AturShift mendaftarkan service worker dengan scope "/", yang bisa
// membajak halaman landing. File ini menggantikannya: begitu terpasang, ia
// menghapus semua cache, mencabut pendaftarannya sendiri, lalu memuat ulang
// semua tab agar landing dan /app/ dimuat langsung dari jaringan.
// Landing TIDAK mendaftarkan service worker ini; browser hanya mengambilnya
// sebagai pembaruan untuk pendaftaran lama.

self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(keys.map((k) => caches.delete(k)));
      await self.registration.unregister();
      const clients = await self.clients.matchAll({ type: 'window' });
      await Promise.all(clients.map((client) => client.navigate(client.url).catch(() => {})));
    })()
  );
});
