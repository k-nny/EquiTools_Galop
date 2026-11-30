// Logique des fonctions Vercel, avec dépendances injectées (testables).

import { appliquerMaj, majDepuisEvenement } from './abonnement.js';
import { jetonBearer, lireCorpsBrut, lireJson, repondre, urlApp } from './http.js';
import { prixPour } from './offres.js';

async function utilisateurConnecte(req, supabase) {
  const jeton = jetonBearer(req);
  if (!jeton) return null;
  const { data, error } = await supabase.auth.getUser(jeton);
  if (error || !data?.user) return null;
  return data.user;
}

async function lireProfil(supabase, userId) {
  const { data, error } = await supabase
    .from('profils')
    .select('id, plan, stripe_customer_id, stripe_subscription_id')
    .eq('id', userId)
    .maybeSingle();
  if (error) throw new Error(`Supabase : ${error.message}`);
  return data;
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
export function creerCheckout({ stripe, supabase, env }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    const utilisateur = await utilisateurConnecte(req, supabase);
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

    const profil = await lireProfil(supabase, utilisateur.id);
    if (!profil) return repondre(res, 404, { erreur: 'profil_absent' });

    // Déjà abonné : changer d'offre ou résilier passe par le portail Stripe,
    // pour ne jamais créer deux abonnements en parallèle.
    if (profil.stripe_subscription_id && profil.stripe_customer_id) {
      const url = await sessionPortail(stripe, profil.stripe_customer_id, env);
      return repondre(res, 200, { url, portail: true });
    }

    let clientId = profil.stripe_customer_id;
    if (!clientId) {
      const client = await stripe.customers.create({
        email: utilisateur.email,
        metadata: { user_id: utilisateur.id },
      });
      clientId = client.id;
      const { error } = await supabase
        .from('profils')
        .update({ stripe_customer_id: clientId })
        .eq('id', utilisateur.id);
      if (error) throw new Error(`Supabase : ${error.message}`);
    }

    const app = urlApp(env);
    const session = await stripe.checkout.sessions.create({
      mode: 'subscription',
      customer: clientId,
      client_reference_id: utilisateur.id,
      line_items: [{ price: choix.prix, quantity: 1 }],
      subscription_data: { metadata: { user_id: utilisateur.id } },
      metadata: { user_id: utilisateur.id },
      success_url: `${app}/?paiement=ok`,
      cancel_url: `${app}/?paiement=annule`,
      locale: 'fr',
    });
    return repondre(res, 200, { url: session.url, portail: false });
  };
}

/** POST /api/portail → {url} du portail Stripe (changer d'offre, résilier, factures). */
export function creerPortail({ stripe, supabase, env }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    const utilisateur = await utilisateurConnecte(req, supabase);
    if (!utilisateur) return repondre(res, 401, { erreur: 'non_connecte' });
    const profil = await lireProfil(supabase, utilisateur.id);
    if (!profil?.stripe_customer_id) return repondre(res, 400, { erreur: 'aucun_abonnement' });
    const url = await sessionPortail(stripe, profil.stripe_customer_id, env);
    return repondre(res, 200, { url });
  };
}

/** POST /api/webhook : événements Stripe signés → mise à jour du plan. */
export function creerWebhook({ stripe, supabase, env }) {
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
    const resultat = await appliquerMaj(maj, supabase);
    return repondre(res, 200, { recu: true, ...resultat });
  };
}

/**
 * POST /api/supprimer-compte : droit à l'effacement (RGPD).
 * Résilie l'abonnement Stripe, puis supprime le profil (et en cascade les
 * réponses et quiz) et le compte Supabase.
 */
export function creerSuppressionCompte({ stripe, supabase }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    const utilisateur = await utilisateurConnecte(req, supabase);
    if (!utilisateur) return repondre(res, 401, { erreur: 'non_connecte' });
    const profil = await lireProfil(supabase, utilisateur.id);
    if (profil?.stripe_subscription_id) {
      await stripe.subscriptions.cancel(profil.stripe_subscription_id);
    }
    const { error: erreurProfil } = await supabase.from('profils').delete().eq('id', utilisateur.id);
    if (erreurProfil) throw new Error(`Supabase : ${erreurProfil.message}`);
    const { error } = await supabase.auth.admin.deleteUser(utilisateur.id);
    if (error) throw new Error(`Supabase : ${error.message}`);
    return repondre(res, 200, { supprime: true });
  };
}
