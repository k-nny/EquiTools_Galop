// Point d'entrée commun des fonctions Vercel.
// Les modules lourds (Stripe, Firebase Admin) sont chargés à la première
// requête : si leur chargement échoue, l'erreur est journalisée clairement
// dans Vercel → Logs et la réponse reste un JSON sobre, au lieu d'un plantage
// « FUNCTION_INVOCATION_FAILED » sans explication.

function echec(res, erreur) {
  console.error('[equitools-galop] démarrage de la fonction impossible :', erreur);
  res.statusCode = 500;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store');
  res.end(JSON.stringify({ erreur: 'demarrage' }));
}

export function lancer(nomHandler) {
  let handler;
  return async (req, res) => {
    if (!handler) {
      try {
        const [{ fonction }, handlers] = await Promise.all([
          import('./dependances.js'),
          import('./handlers.js'),
        ]);
        handler = fonction(handlers[nomHandler]);
      } catch (erreur) {
        return echec(res, erreur);
      }
    }
    return handler(req, res);
  };
}
