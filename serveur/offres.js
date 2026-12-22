// Correspondance entre les niveaux d'offre et les prix Stripe.
// Les identifiants de prix (price_…) viennent des variables d'environnement
// Vercel : rien n'est codé en dur, mode test et mode réel se changent là.

export const NIVEAUX_PAYANTS = ['medium', 'premium'];
export const PERIODES = ['mensuel', 'annuel'];

/** Prix affichés (le montant facturé est celui configuré dans Stripe). */
export const TARIFS = {
  medium: { mensuel: '1,99 €', annuel: '19,90 €' },
  premium: { mensuel: '3,99 €', annuel: '39,90 €' },
};

/** Les mêmes montants, en centimes : comparés à Stripe par le diagnostic. */
export const MONTANTS = {
  medium: { mensuel: 199, annuel: 1990 },
  premium: { mensuel: 399, annuel: 3990 },
};

function nomVariable(niveau, periode) {
  return `STRIPE_PRICE_${niveau.toUpperCase()}_${periode.toUpperCase()}`;
}

/** Identifiant du prix Stripe pour un niveau et une période, ou une erreur. */
export function prixPour(niveau, periode, env) {
  if (!NIVEAUX_PAYANTS.includes(niveau) || !PERIODES.includes(periode)) {
    return { erreur: 'offre_inconnue' };
  }
  const prix = env[nomVariable(niveau, periode)];
  if (!prix) return { erreur: 'prix_non_configure', variable: nomVariable(niveau, periode) };
  return { prix };
}

/** Niveau correspondant à un identifiant de prix Stripe, ou null. */
export function niveauDepuisPrix(prixId, env) {
  for (const niveau of NIVEAUX_PAYANTS) {
    for (const periode of PERIODES) {
      if (env[nomVariable(niveau, periode)] === prixId) return niveau;
    }
  }
  return null;
}
