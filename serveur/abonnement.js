// Des abonnements Stripe à l'offre du profil Firestore.
//
// Principe (v14) : un événement Stripe n'est qu'un SIGNAL. Son contenu peut
// être vieux, arriver deux fois ou dans le désordre. Le serveur ne l'applique
// donc jamais : il relit dans Stripe les abonnements du client, en déduit
// l'offre, et écrit cet état dans le profil. Traiter dix fois le même
// événement donne dix fois le même résultat.
//
// C'est le SEUL chemin qui modifie le plan : les règles Firestore interdisent
// à l'app de l'écrire, donc impossible de changer d'offre sans payer.

import { niveauDepuisPrix } from './offres.js';

/** Nom de l'app dans les métadonnées Stripe (le compte Stripe est partagé en dev). */
export const APP = 'equitools-galop';

/** Événements à cocher sur le point de terminaison du webhook Stripe. */
export const EVENEMENTS_SUIVIS = [
  'checkout.session.completed',
  'customer.subscription.created',
  'customer.subscription.updated',
  'customer.subscription.deleted',
  'invoice.paid',
  'invoice.payment_failed',
];

/** Statuts Stripe qui donnent accès à l'offre payée. */
const STATUTS_PAYES = new Set(['active', 'trialing']);

/**
 * Paiement refusé : l'abonnement existe encore (Stripe relance la carte),
 * mais les avantages sont retirés dès le premier refus (règle du socle).
 */
const STATUTS_IMPAYES = new Set(['past_due', 'unpaid']);

/** Statuts d'un abonnement qui n'existe plus ou n'a jamais commencé. */
const STATUTS_FERMES = new Set(['canceled', 'incomplete', 'incomplete_expired']);

const RANG = { medium: 1, premium: 2 };

const enIso = (secondes) => (secondes ? new Date(secondes * 1000).toISOString() : null);

const idDe = (objetOuId) => (typeof objetOuId === 'string' ? objetOuId : (objetOuId?.id ?? null));

/** Vrai si Stripe répond que l'objet demandé n'existe pas. */
export const estAbsentDeStripe = (erreur) => erreur?.code === 'resource_missing';

function finDePeriode(abonnement) {
  // Selon la version de l'API Stripe, la fin de période est sur
  // l'abonnement ou sur chaque élément de l'abonnement.
  return abonnement.items?.data?.[0]?.current_period_end ?? abonnement.current_period_end ?? null;
}

/**
 * Niveau d'un prix Stripe : d'abord les variables STRIPE_PRICE_*, sinon la
 * métadonnée « niveau » (medium ou premium) posée sur le prix dans Stripe.
 * Un prix vient toujours du compte Stripe de l'éditeur : l'utilisateur ne
 * peut pas le choisir ni le modifier.
 */
export function niveauDuPrix(prix, env) {
  if (!prix?.id) return null;
  const parVariable = niveauDepuisPrix(prix.id, env);
  if (parVariable) return parVariable;
  const meta = prix.metadata?.niveau;
  return meta === 'medium' || meta === 'premium' ? meta : null;
}

const GRATUIT = {
  plan: 'gratuit',
  planFinLe: null,
  planResilie: false,
  planImpaye: false,
  stripeSubscriptionId: null,
};

/**
 * L'offre donnée par l'ensemble des abonnements d'un client.
 *  - payé          → son niveau (le plus élevé s'il y en a plusieurs) ;
 *  - refusé        → Gratuit tout de suite, avec planImpaye et le lien vers
 *                    l'abonnement, pour le régulariser sans en payer un autre ;
 *  - rien d'ouvert → Gratuit.
 * → { champs } à écrire dans le profil, ou { prixInconnu } si un abonnement
 * payé a un prix que rien ne reconnaît (erreur de configuration : on ne
 * touche pas au profil).
 */
export function offreDepuisAbonnements(abonnements, env) {
  const payes = [];
  let prixInconnu;
  let impaye = null;
  for (const abonnement of abonnements) {
    if (STATUTS_PAYES.has(abonnement.status)) {
      const prix = abonnement.items?.data?.[0]?.price;
      const niveau = niveauDuPrix(prix, env);
      if (niveau) payes.push({ abonnement, niveau, fin: finDePeriode(abonnement) ?? 0 });
      else prixInconnu ??= prix?.id ?? '(sans prix)';
    } else if (STATUTS_IMPAYES.has(abonnement.status)) {
      impaye ??= abonnement;
    }
  }

  if (payes.length > 0) {
    payes.sort((a, b) => RANG[b.niveau] - RANG[a.niveau] || b.fin - a.fin);
    if (payes.length > 1) {
      console.warn(`[${APP}] plusieurs abonnements payés pour un client :`, payes.map((p) => p.abonnement.id).join(', '));
    }
    const { abonnement, niveau } = payes[0];
    // Résiliation demandée : l'offre reste jusqu'à la date payée.
    const resilieLe = abonnement.cancel_at ?? (abonnement.cancel_at_period_end ? finDePeriode(abonnement) : null);
    return {
      champs: {
        plan: niveau,
        planFinLe: enIso(resilieLe ?? finDePeriode(abonnement)),
        planResilie: resilieLe !== null,
        planImpaye: false,
        stripeSubscriptionId: abonnement.id,
        stripeCustomerId: idDe(abonnement.customer),
      },
    };
  }
  if (prixInconnu !== undefined) return { prixInconnu };
  if (impaye) {
    return {
      champs: {
        ...GRATUIT,
        planImpaye: true,
        stripeSubscriptionId: impaye.id,
        stripeCustomerId: idDe(impaye.customer),
      },
    };
  }
  return { champs: { ...GRATUIT } };
}

/**
 * Abonnements encore ouverts d'un client Stripe (payés, impayés, en pause).
 * → null si le client n'existe pas dans ce compte Stripe.
 */
export async function abonnementsOuverts(clientId, stripe) {
  try {
    // Sans « status », Stripe renvoie tout sauf les abonnements terminés.
    const liste = await stripe.subscriptions.list({ customer: clientId, limit: 100 });
    return (liste.data ?? []).filter((a) => !STATUTS_FERMES.has(a.status));
  } catch (erreur) {
    if (estAbsentDeStripe(erreur)) return null;
    throw erreur;
  }
}

/**
 * Relit les abonnements d'un profil dans Stripe et écrit l'offre qui en
 * découle. Appelé par le webhook, au retour du paiement, par le bouton
 * « Actualiser mon offre » et au début d'un quiz si la période est passée.
 *
 * L'heure de lecture est gardée dans le profil (stripeLuLe) : si deux
 * lectures se croisent, la plus ancienne n'écrase pas la plus récente.
 *
 * → { plan, impaye } | { aucun: true } | { prixInconnu } | { ignore }
 */
export async function relireOffre(profil, { stripe, profils, env, clientId = null, maintenant = Date.now }) {
  const clients = [...new Set([profil.stripeCustomerId, clientId].filter(Boolean))];
  if (clients.length === 0) return { aucun: true };

  const luLe = maintenant();
  const lectures = await Promise.all(clients.map((id) => abonnementsOuverts(id, stripe)));
  // Client inconnu de ce compte Stripe (clé d'un autre compte ?) : on ne
  // retire pas une offre sur une erreur de configuration.
  if (lectures.every((l) => l === null)) return { aucun: true, clientAbsent: true };

  const resultat = offreDepuisAbonnements(lectures.flatMap((l) => l ?? []), env);
  if (resultat.prixInconnu !== undefined) {
    console.error(`[${APP}] abonnement payé avec un prix inconnu :`, resultat.prixInconnu);
    return resultat;
  }
  const ecrit = await profils.ecrireOffre(profil.id, { ...resultat.champs, stripeLuLe: luLe });
  if (!ecrit) return { ignore: 'lecture_depassee' };
  return {
    plan: resultat.champs.plan,
    planFinLe: resultat.champs.planFinLe,
    impaye: resultat.champs.planImpaye,
    ...(resultat.champs.stripeSubscriptionId ? {} : { aucun: true }),
  };
}

/** Métadonnées utiles d'un événement, selon le type d'objet qu'il porte. */
function metadonnees(objet) {
  return {
    ...(objet.parent?.subscription_details?.metadata ?? objet.subscription_details?.metadata ?? {}),
    ...(objet.metadata ?? {}),
  };
}

/**
 * Traite un événement Stripe déjà vérifié.
 * Le compte Stripe de dev est commun aux applis EquiTools : un événement qui
 * ne correspond à aucun profil Galop est ignoré, sans rien créer.
 */
export async function traiterEvenement(evenement, { stripe, profils, env, maintenant }) {
  if (!EVENEMENTS_SUIVIS.includes(evenement.type)) return { ignore: evenement.type };
  const objet = evenement.data.object;
  const clientId = idDe(objet.customer);
  if (!clientId) return { ignore: 'sans_client' };

  const meta = metadonnees(objet);
  if (meta.app && meta.app !== APP) return { ignore: 'autre_application' };

  let profil = await profils.trouverParClient(clientId);
  if (!profil) {
    const uid = meta.user_id ?? objet.client_reference_id;
    if (typeof uid === 'string' && uid !== '') profil = await profils.lire(uid);
  }
  if (!profil) return { ignore: 'profil_inconnu' };
  return relireOffre(profil, { stripe, profils, env, clientId, maintenant });
}

/**
 * L'offre du profil est-elle à revérifier ? Oui si la période payée est
 * passée : le renouvellement ou la fin n'a pas été enregistré.
 */
export function offreDepassee(profil, maintenant) {
  if (!profil || profil.vie === true || !profil.stripeCustomerId) return false;
  if (!profil.plan || profil.plan === 'gratuit' || typeof profil.planFinLe !== 'string') return false;
  const fin = Date.parse(profil.planFinLe);
  return Number.isFinite(fin) && fin < maintenant;
}
