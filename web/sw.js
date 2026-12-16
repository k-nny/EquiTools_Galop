// EquiTools Galop : révision hors ligne.
// - index.html : réseau d'abord (nouvelle version dès qu'on est en ligne),
//   copie en cache sinon ;
// - fichiers de l'app, contenu, schémas, photos, CanvasKit et polices :
//   cache d'abord, mis en cache au premier usage ;
// - jamais l'API (/api), Firebase ni Stripe : ils ont besoin du réseau.
const VERSION = 'v12.5';
const CACHE = `equitools-galop-${VERSION}`;
const ESSENTIELS = ['./', 'index.html', 'flutter_bootstrap.js', 'main.dart.js', 'manifest.json', 'favicon.png'];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE)
      .then((cache) => cache.addAll(ESSENTIELS).catch(() => undefined))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((cles) => Promise.all(cles.filter((c) => c.startsWith('equitools-galop-') && c !== CACHE).map((c) => caches.delete(c))))
      .then(() => self.clients.claim()),
  );
});

function aMettreEnCache(url) {
  if (url.origin === self.location.origin) {
    return !url.pathname.startsWith('/api/');
  }
  // Moteur de rendu et polices servis par Google.
  return url.hostname === 'www.gstatic.com' || url.hostname === 'fonts.gstatic.com' || url.hostname === 'fonts.googleapis.com';
}

self.addEventListener('fetch', (event) => {
  const requete = event.request;
  if (requete.method !== 'GET') return;
  const url = new URL(requete.url);
  if (!aMettreEnCache(url)) return;

  // Images, polices et moteur de rendu ne changent pas sans changer de nom :
  // cache d'abord. Tout le reste de l'app (index.html, main.dart.js, contenu
  // des Galops, manifestes) : réseau d'abord, pour toujours avoir la dernière
  // version en ligne, et le cache hors ligne.
  const stable = url.origin !== self.location.origin
    || /\.(png|jpe?g|webp|svg|ico|ttf|otf|woff2?|wasm)$/.test(url.pathname)
    || url.pathname.startsWith('/canvaskit/');
  if (!stable) {
    // Réseau d'abord : on garde la dernière version, le cache sert hors ligne.
    event.respondWith(
      fetch(requete)
        .then((reponse) => {
          if (reponse.ok) {
            const copie = reponse.clone();
            caches.open(CACHE).then((cache) => cache.put(requete, copie));
          }
          return reponse;
        })
        .catch(() => caches.match(requete).then((r) => r
          || (requete.mode === 'navigate' ? caches.match('index.html') : Response.error()))),
    );
    return;
  }

  // Cache d'abord pour le reste.
  event.respondWith(
    caches.match(requete).then((enCache) => enCache || fetch(requete).then((reponse) => {
      if (reponse.ok || reponse.type === 'opaque') {
        const copie = reponse.clone();
        caches.open(CACHE).then((cache) => cache.put(requete, copie));
      }
      return reponse;
    })),
  );
});
