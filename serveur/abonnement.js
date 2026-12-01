// Traduction des événements Stripe en niveau d'offre sur le profil Firestore.
// C'est le SEUL chemin qui modifie le plan : les règles Firestore interdisent
// à l'app de l'écrire, donc impossible de changer d'offre sans payer.

import { niveauDepuisPrix } from './offres.js';

/** Statuts Stripe qui donnent accès à l'offre payée. */
const STATUTS_ACTIFS = new Set(['active', 'trialing', 'past_due']);

function finDePeriode(abonnement) {
  // Selon la version de l'API Stripe, la fin de période est sur
  // l'abonnement ou sur chaque élément de l'abonnement.
  const secondes =
    abonnement.current_period_end ?? abonnement.items?.data?.[0]?.current_period_end ?? null;
  return secondes ? new Date(secondes * 1000).toISOString() : null;
}

/**
 * Niveau donné par un abonnement Stripe.
 * @returns {{plan: string, planFinLe: string|null, actif: boolean}}
 */
export function planDepuisAbonnement(abonnement, env) {
  const prixId = abonnement.items?.data?.[0]?.price?.id;
  const niveau = prixId ? niveauDepuisPrix(prixId, env) : null;
  const actif = STATUTS_ACTIFS.has(abonnement.status) && niveau !== null;
  return {
    plan: actif ? niveau : 'gratuit',
    planFinLe: actif ? finDePeriode(abonnement) : null,
    actif,
  };
}

/**
 * Mise à jour à appliquer au profil pour un événement Stripe, ou null si
 * l'événement ne concerne pas les abonnements.
 */
export async function majDepuisEvenement(evenement, { stripe, env }) {
  let abonnement;
  switch (evenement.type) {
    case 'checkout.session.completed': {
      const session = evenement.data.object;
      if (session.mode !== 'subscription' || !session.subscription) return null;
      abonnement = await stripe.subscriptions.retrieve(session.subscription);
      abonnement.metadata = { ...(abonnement.metadata ?? {}) };
      abonnement.metadata.user_id ??= session.client_reference_id ?? session.metadata?.user_id;
      break;
    }
    case 'customer.subscription.created':
    case 'customer.subscription.updated':
    case 'customer.subscription.deleted':
      abonnement = evenement.data.object;
      break;
    default:
      return null;
  }

  const supprime = evenement.type === 'customer.subscription.deleted';
  const { plan, planFinLe, actif } = planDepuisAbonnement(abonnement, env);
  const clientId = typeof abonnement.customer === 'string' ? abonnement.customer : abonnement.customer?.id;
  return {
    userId: abonnement.metadata?.user_id ?? null,
    clientId: clientId ?? null,
    abonnementId: abonnement.id,
    plan: supprime ? 'gratuit' : plan,
    planFinLe: supprime ? null : planFinLe,
    actif: supprime ? false : actif,
  };
}

/**
 * Applique la mise à jour au profil (Firebase Admin).
 * Un abonnement inactif ne rétrograde le profil que s'il est bien
 * l'abonnement en cours : un vieil abonnement supprimé n'efface pas le nouveau.
 */
export async function appliquerMaj(maj, profils) {
  let uid = maj.userId;
  if (!uid && maj.clientId) uid = (await profils.trouverParClient(maj.clientId))?.id ?? null;
  if (!uid) return { ignore: 'ni_utilisateur_ni_client' };

  if (maj.actif) {
    await profils.maj(uid, {
      plan: maj.plan,
      planFinLe: maj.planFinLe,
      stripeSubscriptionId: maj.abonnementId,
      ...(maj.clientId ? { stripeCustomerId: maj.clientId } : {}),
    });
    return { ok: true };
  }

  const profil = await profils.lire(uid);
  if (profil?.stripeSubscriptionId !== maj.abonnementId) return { ignore: 'ancien_abonnement' };
  await profils.maj(uid, { plan: 'gratuit', planFinLe: null, stripeSubscriptionId: null });
  return { ok: true };
}
