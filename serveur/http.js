// Petits utilitaires HTTP, indépendants des helpers Vercel (testables).

export function repondre(res, statut, corps) {
  res.statusCode = statut;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store');
  res.end(JSON.stringify(corps));
}

/** Corps brut de la requête (le webhook Stripe en a besoin pour la signature). */
export async function lireCorpsBrut(req) {
  if (Buffer.isBuffer(req.rawBody)) return req.rawBody;
  const morceaux = [];
  for await (const morceau of req) {
    morceaux.push(typeof morceau === 'string' ? Buffer.from(morceau) : morceau);
  }
  return Buffer.concat(morceaux);
}

/** Corps JSON, limité à 10 ko. */
export async function lireJson(req) {
  const brut = await lireCorpsBrut(req);
  if (brut.length > 10_000) throw new Error('corps_trop_gros');
  if (brut.length === 0) return {};
  return JSON.parse(brut.toString('utf8'));
}

export function jetonBearer(req) {
  const entete = req.headers?.authorization ?? req.headers?.Authorization ?? '';
  const correspondance = /^Bearer\s+(.+)$/i.exec(entete);
  return correspondance ? correspondance[1].trim() : null;
}

/**
 * Adresse publique de l'app, pour les retours depuis Stripe.
 * Sur un aperçu Vercel, c'est l'adresse d'où vient la demande : revenir sur un
 * autre domaine ferait perdre la session, donc l'activation au retour.
 */
export function urlApp(env, req) {
  if (env.VERCEL_ENV === 'preview') {
    const hote = String(req?.headers?.['x-forwarded-host'] ?? req?.headers?.host ?? '');
    if (/^[a-z0-9-]+\.vercel\.app$/i.test(hote)) return `https://${hote}`;
    if (env.VERCEL_BRANCH_URL) return `https://${env.VERCEL_BRANCH_URL}`;
  }
  if (env.APP_URL) return env.APP_URL.replace(/\/+$/, '');
  if (env.VERCEL_PROJECT_PRODUCTION_URL) return `https://${env.VERCEL_PROJECT_PRODUCTION_URL}`;
  if (env.VERCEL_URL) return `https://${env.VERCEL_URL}`;
  return 'http://localhost:8080';
}
