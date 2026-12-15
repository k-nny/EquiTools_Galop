// Démarrage de l'app web (modèle lu par `flutter build web`, qui remplace
// les deux lignes {{…}}). Le service worker de Flutter n'est pas utilisé :
// sw.js (le nôtre) garde l'app et son contenu pour réviser hors ligne.
{{flutter_js}}
{{flutter_build_config}}

if ('serviceWorker' in navigator) {
  window.addEventListener('load', function () {
    navigator.serviceWorker.register('sw.js').catch(function () {
      // Hors ligne indisponible (navigation privée…) : l'app marche quand même.
    });
  });
}

_flutter.loader.load();
