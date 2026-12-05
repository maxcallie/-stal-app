// Vervangt de oude service worker van eerdere versies: ruimt de opgeslagen app op
// en laadt de pagina één keer opnieuw, zodat iedereen de nieuwste versie krijgt.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const sleutels = await caches.keys();
    await Promise.all(sleutels.map((k) => caches.delete(k)));
    await self.registration.unregister();
    if (sleutels.length > 0) {
      const vensters = await self.clients.matchAll({ type: 'window' });
      vensters.forEach((v) => v.navigate(v.url));
    }
  })());
});
