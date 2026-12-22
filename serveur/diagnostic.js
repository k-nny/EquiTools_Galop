// Diagnostic du paiement, affiché dans l'administration : dit précisément ce
// qui manque entre Vercel et Stripe, sans jamais renvoyer un secret.

import { EVENEMENTS_SUIVIS, niveauDuPrix } from './abonnement.js';
import { urlApp } from './http.js';
import { MONTANTS, NIVEAUX_PAYANTS, PERIODES, prixPour } from './offres.js';

const INTERVALLES = { mensuel: 'month', annuel: 'year' };

const euros = (centimes) => `${(centimes / 100).toFixed(2).replace('.', ',')} €`;

const ok = (titre, detail) => ({ etat: 'ok', titre, detail });
const attention = (titre, detail) => ({ etat: 'attention', titre, detail });
const erreur = (titre, detail) => ({ etat: 'erreur', titre, detail });

/** « test », « reel » ou null d'après le début de la clé secrète. */
export function modeDeLaCle(cle) {
  const m = /^(?:sk|rk)_(test|live)_/.exec(String(cle ?? ''));
  return m ? (m[1] === 'test' ? 'test' : 'reel') : null;
}

async function verifierPrix(niveau, periode, { stripe, env }) {
  const titre = `Prix ${niveau} ${periode}`;
  const choix = prixPour(niveau, periode, env);
  if (choix.erreur) return erreur(titre, `La variable ${choix.variable} est vide dans Vercel.`);
  const variable = `STRIPE_PRICE_${niveau.toUpperCase()}_${periode.toUpperCase()}`;
  let prix;
  try {
    prix = await stripe.prices.retrieve(choix.prix);
  } catch (e) {
    return e?.code === 'resource_missing'
      ? erreur(titre, `${variable} contient un prix qui n’existe pas dans ce compte Stripe et ce mode.`)
      : erreur(titre, 'Stripe n’a pas pu lire ce prix.');
  }
  if (!prix.active) return erreur(titre, 'Ce prix est archivé dans Stripe.');
  if (prix.recurring?.interval !== INTERVALLES[periode] || (prix.recurring?.interval_count ?? 1) !== 1) {
    return erreur(titre, `Ce prix n’est pas un abonnement ${periode}.`);
  }
  if (niveauDuPrix(prix, env) !== niveau) return erreur(titre, 'Le même prix est utilisé pour deux offres.');
  const attendu = MONTANTS[niveau][periode];
  if (prix.currency !== 'eur' || prix.unit_amount !== attendu) {
    return attention(titre, `L’app affiche ${euros(attendu)}, Stripe facture ${euros(prix.unit_amount ?? 0)} (${prix.currency}).`);
  }
  return ok(titre, euros(attendu));
}

function analyserUrl(url) {
  try {
    return new URL(url);
  } catch {
    return null;
  }
}

async function verifierPointDeTerminaison({ stripe, env, hote }) {
  const titre = 'Webhook déclaré dans Stripe';
  let liste;
  try {
    liste = (await stripe.webhookEndpoints.list({ limit: 100 })).data ?? [];
  } catch {
    return attention(titre, 'Stripe refuse de lister les webhooks avec cette clé. Vérifie-les à la main dans Stripe.');
  }
  const points = liste.map((p) => ({ ...p, adresse: analyserUrl(p.url) })).filter((p) => p.adresse?.pathname === '/api/webhook');
  const point = points.find((p) => p.adresse.host === hote && p.status === 'enabled') ?? points.find((p) => p.adresse.host === hote);
  if (!point) {
    const autres = [...new Set(points.map((p) => p.adresse.host))];
    return erreur(
      titre,
      `Aucun webhook vers https://${hote}/api/webhook.` + (autres.length > 0 ? ` Trouvé pour : ${autres.join(', ')}.` : ''),
    );
  }
  if (point.status !== 'enabled') return erreur(titre, 'Le webhook existe, mais il est désactivé dans Stripe.');
  const actifs = point.enabled_events ?? [];
  const manquants = actifs.includes('*') ? [] : EVENEMENTS_SUIVIS.filter((e) => !actifs.includes(e));
  if (manquants.length > 0) return erreur(titre, `Événements à ajouter : ${manquants.join(', ')}.`);
  if (env.VERCEL_ENV === 'preview' && !point.adresse.searchParams.has('x-vercel-protection-bypass')) {
    return attention(titre, 'Aperçu Vercel : si le site est protégé, ajoute le jeton de contournement à l’adresse du webhook.');
  }
  return ok(titre, `https://${hote}/api/webhook`);
}

async function verifierPortail({ stripe, env }) {
  const titre = 'Portail client Stripe';
  try {
    const configuration = env.STRIPE_PORTAIL_CONFIG
      ? await stripe.billingPortal.configurations.retrieve(env.STRIPE_PORTAIL_CONFIG)
      : (await stripe.billingPortal.configurations.list({ is_default: true, limit: 1 })).data?.[0];
    if (!configuration) return erreur(titre, 'Aucune configuration : enregistre le portail une première fois dans Stripe.');
    if (!configuration.active) return erreur(titre, 'La configuration du portail est désactivée.');
    if (!configuration.features?.subscription_cancel?.enabled) return erreur(titre, 'La résiliation n’est pas autorisée dans le portail.');
    if (!configuration.features?.subscription_update?.enabled) return attention(titre, 'Le changement d’offre n’est pas autorisé dans le portail.');
    return ok(titre, 'Résiliation et changement d’offre autorisés.');
  } catch (e) {
    return e?.code === 'resource_missing'
      ? erreur(titre, 'STRIPE_PORTAIL_CONFIG ne correspond à aucune configuration de ce compte.')
      : attention(titre, 'Stripe n’a pas pu lire la configuration du portail.');
  }
}

/** → { mode, points: [{etat, titre, detail}], dernier, dernierApplique } */
export async function diagnostiquerPaiement({ stripe, env, suivi, req }) {
  const adresse = urlApp(env, req);
  const hote = analyserUrl(adresse)?.host ?? '';
  const mode = modeDeLaCle(env.STRIPE_SECRET_KEY);
  const secret = String(env.STRIPE_WEBHOOK_SECRET ?? '').trim();

  const [prix, point, portail, recus] = await Promise.all([
    Promise.all(NIVEAUX_PAYANTS.flatMap((n) => PERIODES.map((p) => verifierPrix(n, p, { stripe, env })))),
    verifierPointDeTerminaison({ stripe, env, hote }),
    verifierPortail({ stripe, env }),
    suivi.lireWebhook().catch(() => null),
  ]);

  return {
    mode,
    points: [
      mode ? ok('Clé Stripe', mode === 'test' ? 'Mode test' : 'Mode réel') : erreur('Clé Stripe', 'STRIPE_SECRET_KEY doit commencer par sk_test_ ou sk_live_.'),
      ok('Adresse de retour', adresse),
      ...prix,
      point,
      secret.startsWith('whsec_')
        ? ok('Secret du webhook', 'Renseigné. Il est juste si un événement a été reçu après son enregistrement.')
        : erreur('Secret du webhook', 'STRIPE_WEBHOOK_SECRET doit contenir le secret whsec_… de ce webhook.'),
      recus?.dernier
        ? ok('Dernier événement reçu', null)
        : erreur('Dernier événement reçu', 'Aucun événement Stripe n’est encore arrivé avec une signature valide.'),
      portail,
    ],
    dernier: recus?.dernier ?? null,
    dernierApplique: recus?.dernierApplique ?? null,
  };
}
