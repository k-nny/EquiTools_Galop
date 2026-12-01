// Logique des fonctions Vercel, avec dépendances injectées (testables).
//   auth    : { verifierJeton(jeton) → {id, email} | null, supprimerUtilisateur(uid) }
//   profils : { lire(uid), maj(uid, champs), trouverParClient(clientId), supprimer(uid) }
//   stripe  : client Stripe

import { appliquerMaj, majDepuisEvenement } from './abonnement.js';
import { jetonBearer, lireCorpsBrut, lireJson, repondre, urlApp } from './http.js';
import { prixPour } from './offres.js';

async function utilisateurConnecte(req, auth) {
  const jeton = jetonBearer(req);
  if (!jeton) return null;
  return auth.verifierJeton(jeton);
}

async function sessionPortail(stripe, clientId, env) {
  const session = await stripe.billingPortal.sessions.create({
    customer: clientId,
    return_url: `${urlApp(env)}/`,
    locale: 'fr',
  });
  return session.url;
}

/** POST /api/checkout {niveau, periode} → {url} vers Stripe Checkout. */
export function creerCheckout({ stripe, auth, profils, env }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    const utilisateur = await utilisateurConnecte(req, auth);
    if (!utilisateur) return repondre(res, 401, { erreur: 'non_connecte' });

    let corps;
    try {
      corps = await lireJson(req);
    } catch {
      return repondre(res, 400, { erreur: 'corps_invalide' });
    }
    const choix = prixPour(corps.niveau, corps.periode, env);
    if (choix.erreur === 'offre_inconnue') return repondre(res, 400, { erreur: choix.erreur });
    if (choix.erreur) return repondre(res, 500, { erreur: choix.erreur });

    const profil = await profils.lire(utilisateur.id);
    if (!profil) return repondre(res, 404, { erreur: 'profil_absent' });

    // Déjà abonné : changer d'offre ou résilier passe par le portail Stripe,
    // pour ne jamais créer deux abonnements en parallèle.
    if (profil.stripeSubscriptionId && profil.stripeCustomerId) {
      const url = await sessionPortail(stripe, profil.stripeCustomerId, env);
      return repondre(res, 200, { url, portail: true });
    }

    let clientId = profil.stripeCustomerId;
    if (!clientId) {
      const client = await stripe.customers.create({
        email: utilisateur.email ?? undefined,
        metadata: { user_id: utilisateur.id, app: 'equitools-galop' },
      });
      clientId = client.id;
      await profils.maj(utilisateur.id, { stripeCustomerId: clientId });
    }

    const app = urlApp(env);
    const session = await stripe.checkout.sessions.create({
      mode: 'subscription',
      customer: clientId,
      client_reference_id: utilisateur.id,
      line_items: [{ price: choix.prix, quantity: 1 }],
      subscription_data: { metadata: { user_id: utilisateur.id, app: 'equitools-galop' } },
      metadata: { user_id: utilisateur.id },
      success_url: `${app}/?paiement=ok`,
      cancel_url: `${app}/?paiement=annule`,
      locale: 'fr',
    });
    return repondre(res, 200, { url: session.url, portail: false });
  };
}

/** POST /api/portail → {url} du portail Stripe (changer d'offre, résilier, factures). */
export function creerPortail({ stripe, auth, profils, env }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    const utilisateur = await utilisateurConnecte(req, auth);
    if (!utilisateur) return repondre(res, 401, { erreur: 'non_connecte' });
    const profil = await profils.lire(utilisateur.id);
    if (!profil?.stripeCustomerId) return repondre(res, 400, { erreur: 'aucun_abonnement' });
    const url = await sessionPortail(stripe, profil.stripeCustomerId, env);
    return repondre(res, 200, { url });
  };
}

/** POST /api/webhook : événements Stripe signés → mise à jour du plan. */
export function creerWebhook({ stripe, profils, env }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    let evenement;
    try {
      const brut = await lireCorpsBrut(req);
      evenement = stripe.webhooks.constructEvent(
        brut,
        req.headers['stripe-signature'],
        env.STRIPE_WEBHOOK_SECRET,
      );
    } catch {
      return repondre(res, 400, { erreur: 'signature_invalide' });
    }
    const maj = await majDepuisEvenement(evenement, { stripe, env });
    if (!maj) return repondre(res, 200, { recu: true, ignore: evenement.type });
    const resultat = await appliquerMaj(maj, profils);
    return repondre(res, 200, { recu: true, ...resultat });
  };
}

/**
 * POST /api/supprimer-compte : droit à l'effacement (RGPD).
 * Résilie l'abonnement Stripe, supprime le profil, puis le compte Firebase.
 * Le compte et l'abonnement sont propres à EquiTools Galop : les autres
 * applications EquiTools ne sont pas concernées.
 */
export function creerSuppressionCompte({ stripe, auth, profils }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    const utilisateur = await utilisateurConnecte(req, auth);
    if (!utilisateur) return repondre(res, 401, { erreur: 'non_connecte' });
    const profil = await profils.lire(utilisateur.id);
    if (profil?.stripeSubscriptionId) {
      await stripe.subscriptions.cancel(profil.stripeSubscriptionId);
    }
    await profils.supprimer(utilisateur.id);
    await auth.supprimerUtilisateur(utilisateur.id);
    return repondre(res, 200, { supprime: true });
  };
}
