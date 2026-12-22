// Logique des fonctions Vercel, avec dépendances injectées (testables).
//   auth    : { verifierJeton(jeton) → {id, email} | null, supprimerUtilisateur(uid),
//               trouverParEmail(email) → {id, email} | null, emailDe(uid) → email | null }
//   profils : { lire(uid), maj(uid, champs), trouverParClient(clientId), supprimer(uid),
//               ecrireOffre(uid, champs) → bool : offre lue dans Stripe, en transaction,
//               decompterQuiz(uid, calcul, enCours) : transaction lecture → calcul(profil) →
//               écriture de quotas et du quiz en cours,
//               listerVie() → [profil], compter() → {comptes, gratuit, medium, premium, vie} }
//   journal : { ajouter(entree), lister(n) } (collection admin_journal)
//   suivi   : { noterWebhook(champs), lireWebhook() } (etat_serveur/stripe)
//   stats   : { ajouter(galopId, reponses), lire(galopId) } (stats_questions, anonymes)
//   statuts : { definir(galopId, statuts), lire(galopId) } (statuts_contenu)
//   stripe  : client Stripe

import { APP, abonnementsOuverts, estAbsentDeStripe, offreDepassee, relireOffre, traiterEvenement } from './abonnement.js';
import { NB_VIE_ATTENDU, emailValide, estAdmin, estCodeGalop, validerCodePromo, vuePromo } from './admin.js';
import { diagnostiquerPaiement } from './diagnostic.js';
import { jetonBearer, lireCorpsBrut, lireJson, repondre, urlApp } from './http.js';
import { niveauDepuisPrix, prixPour } from './offres.js';
import {
  debutDuMoisParis,
  lireStatistiques,
  plusRatees,
  resumerRevenus,
  validerCorrection,
  validerNouvelleQuestion,
  validerStatuts,
} from './contenu.js';
import { decompter, galopValide, lireDebutQuiz, moisDe, nouveauQuizEnCours } from './quota.js';

async function utilisateurConnecte(req, auth) {
  const jeton = jetonBearer(req);
  if (!jeton) return null;
  return auth.verifierJeton(jeton);
}

async function sessionPortail(stripe, clientId, env, req) {
  const session = await stripe.billingPortal.sessions.create({
    customer: clientId,
    return_url: `${urlApp(env, req)}/?abonnement=retour`,
    locale: 'fr',
    // Compte Stripe partagé par plusieurs applis : un portail propre à Galop
    // évite de proposer les offres des autres.
    ...(env.STRIPE_PORTAIL_CONFIG ? { configuration: env.STRIPE_PORTAIL_CONFIG } : {}),
  });
  return session.url;
}

/** Ferme les pages de paiement restées ouvertes : on ne peut pas payer deux fois. */
async function fermerPaiementsOuverts(stripe, clientId) {
  try {
    const { data } = await stripe.checkout.sessions.list({ customer: clientId, status: 'open', limit: 20 });
    await Promise.all((data ?? []).map((s) => stripe.checkout.sessions.expire(s.id)));
  } catch (erreur) {
    console.warn('[equitools-galop] pages de paiement non fermées :', erreur?.message);
  }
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

    // Premium à vie (accordé par l'admin) : rien à payer.
    if (profil.vie === true) return repondre(res, 409, { erreur: 'premium_a_vie' });

    let clientId = profil.stripeCustomerId ?? null;
    if (clientId) {
      // On demande à Stripe, pas au profil : si le webhook a été manqué, le
      // profil peut ignorer un abonnement en cours. Payé, impayé ou en pause,
      // un abonnement ouvert se gère dans le portail : jamais deux à la fois.
      const ouverts = await abonnementsOuverts(clientId, stripe);
      if (ouverts === null) {
        clientId = null; // client d'un autre compte ou d'un autre mode Stripe
      } else if (ouverts.length > 0) {
        await relireOffre(profil, { stripe, profils, env });
        const url = await sessionPortail(stripe, clientId, env, req);
        return repondre(res, 200, { url, portail: true });
      } else {
        await fermerPaiementsOuverts(stripe, clientId);
      }
    }

    // Deux clics rapprochés ne créent qu'un seul client Stripe.
    const nouveauClient = async (precedent) => {
      const client = await stripe.customers.create(
        { email: utilisateur.email ?? undefined, metadata: { user_id: utilisateur.id, app: APP } },
        { idempotencyKey: `galop-client-${utilisateur.id}-${precedent ?? 'premier'}` },
      );
      await profils.maj(utilisateur.id, { stripeCustomerId: client.id });
      return client.id;
    };
    clientId ??= await nouveauClient(profil.stripeCustomerId);

    const app = urlApp(env, req);
    const parametres = {
      mode: 'subscription',
      client_reference_id: utilisateur.id,
      line_items: [{ price: choix.prix, quantity: 1 }],
      subscription_data: { metadata: { user_id: utilisateur.id, app: APP } },
      metadata: { user_id: utilisateur.id, app: APP },
      // Codes promo créés depuis l'administration (champ sur la page Stripe).
      allow_promotion_codes: true,
      success_url: `${app}/?paiement=ok`,
      cancel_url: `${app}/?paiement=annule`,
      locale: 'fr',
      // Case à cocher obligatoire sur la page de paiement : acceptation des
      // conditions de vente et demande d'activation immédiate (droit de
      // rétractation). Activée par STRIPE_CONSENTEMENT_CGV=oui, une fois
      // l'adresse des conditions renseignée dans Stripe (Paramètres → Public).
      ...(env.STRIPE_CONSENTEMENT_CGV === 'oui'
        ? {
            consent_collection: { terms_of_service: 'required' },
            custom_text: {
              terms_of_service_acceptance: {
                message:
                  `J'accepte les [conditions de vente](${app}/conditions-de-vente.html) et je demande l'activation immédiate ` +
                  "de mon abonnement. Si je me rétracte dans les 14 jours, je paierai la part de l'abonnement déjà utilisée.",
              },
            },
          }
        : {}),
    };
    let session;
    try {
      session = await stripe.checkout.sessions.create({ ...parametres, customer: clientId });
    } catch (erreur) {
      // Client supprimé à la main dans Stripe : on repart avec un nouveau.
      if (!estAbsentDeStripe(erreur) || erreur.param !== 'customer') throw erreur;
      session = await stripe.checkout.sessions.create({ ...parametres, customer: await nouveauClient(clientId) });
    }
    return repondre(res, 200, { url: session.url, portail: false });
  };
}

/** Page Stripe de la facture à régler, ou null s'il n'y en a pas. */
async function factureARegler(stripe, clientId) {
  const { data } = await stripe.invoices.list({ customer: clientId, status: 'open', limit: 10 });
  return (data ?? []).find((f) => f.hosted_invoice_url)?.hosted_invoice_url ?? null;
}

/**
 * POST /api/portail {regler?} → {url} du portail Stripe (changer d'offre,
 * résilier, factures). Avec regler: true, la page de la facture refusée, pour
 * la payer tout de suite avec une autre carte.
 */
export function creerPortail({ stripe, auth, profils, env }) {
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
    const profil = await profils.lire(utilisateur.id);
    if (!profil?.stripeCustomerId) return repondre(res, 400, { erreur: 'aucun_abonnement' });
    if (corps?.regler === true) {
      const facture = await factureARegler(stripe, profil.stripeCustomerId);
      if (facture) return repondre(res, 200, { url: facture, facture: true });
    }
    const url = await sessionPortail(stripe, profil.stripeCustomerId, env, req);
    return repondre(res, 200, { url });
  };
}

/**
 * POST /api/webhook : signal signé de Stripe → relecture de l'abonnement.
 * 200 : traité ou sans rapport avec Galop. 400 : signature refusée.
 * 500 : Stripe ou Firestore indisponible ; Stripe renverra l'événement.
 */
export function creerWebhook({ stripe, profils, suivi, env, maintenant = Date.now }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    const secret = String(env.STRIPE_WEBHOOK_SECRET ?? '').trim();
    if (!secret) {
      console.error('[equitools-galop] STRIPE_WEBHOOK_SECRET est vide : aucun événement ne peut être vérifié.');
      return repondre(res, 500, { erreur: 'webhook_non_configure' });
    }
    let evenement;
    try {
      const brut = await lireCorpsBrut(req);
      evenement = stripe.webhooks.constructEvent(brut, req.headers['stripe-signature'], secret);
    } catch {
      console.error('[equitools-galop] webhook : signature refusée. STRIPE_WEBHOOK_SECRET est-il celui de ce point de terminaison ?');
      return repondre(res, 400, { erreur: 'signature_invalide' });
    }
    const resultat = await traiterEvenement(evenement, { stripe, profils, env, maintenant });

    // Trace pour le diagnostic : sans elle, l'offre est quand même à jour.
    const trace = { type: evenement.type, le: maintenant() };
    await suivi
      ?.noterWebhook(resultat.ignore ? { dernier: trace } : { dernier: trace, dernierApplique: trace })
      .catch((e) => console.error('[equitools-galop] webhook : trace', e));
    return repondre(res, 200, { recu: true, ...resultat });
  };
}

/**
 * POST /api/synchroniser : relit l'abonnement de l'utilisateur dans Stripe
 * et met son profil à jour. Appelé par l'app au retour du paiement ou du
 * portail, par « Actualiser mon offre », et quand la période payée est
 * passée : l'offre est juste même si le webhook n'est pas arrivé. Ne fait que
 * recopier ce que Stripe indique : impossible de changer d'offre sans payer.
 * → 200 {plan, impaye} | 200 {plan, aucun: true} | 409 {erreur: 'prix_inconnu'}
 */
export function creerSynchronisation({ stripe, auth, profils, env }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    const utilisateur = await utilisateurConnecte(req, auth);
    if (!utilisateur) return repondre(res, 401, { erreur: 'non_connecte' });
    const profil = await profils.lire(utilisateur.id);
    if (!profil) return repondre(res, 404, { erreur: 'profil_absent' });
    if (profil.vie === true) return repondre(res, 200, { plan: 'premium', vie: true });

    const resultat = await relireOffre(profil, { stripe, profils, env });
    if (resultat.prixInconnu !== undefined) {
      return repondre(res, 409, {
        erreur: 'prix_inconnu',
        message: 'Ton paiement est bien enregistré, mais l’offre n’est pas reconnue. Écris-nous : nous l’activons à la main.',
      });
    }
    if (resultat.plan === undefined) {
      // Rien de lu dans Stripe, ou une lecture plus récente est passée.
      const actuel = resultat.ignore ? await profils.lire(utilisateur.id) : profil;
      return repondre(res, 200, {
        plan: actuel?.plan ?? 'gratuit',
        impaye: actuel?.planImpaye === true,
        ...(resultat.aucun ? { aucun: true } : {}),
      });
    }
    return repondre(res, 200, resultat);
  };
}

/**
 * POST /api/supprimer-compte : droit à l'effacement (RGPD).
 * Résilie tout abonnement encore ouvert (même impayé), supprime le profil,
 * puis le compte Firebase. Ne concerne que Galop : les autres applications
 * EquiTools ne sont pas concernées.
 */
export function creerSuppressionCompte({ stripe, auth, profils }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    const utilisateur = await utilisateurConnecte(req, auth);
    if (!utilisateur) return repondre(res, 401, { erreur: 'non_connecte' });
    const profil = await profils.lire(utilisateur.id);
    if (profil?.stripeCustomerId) {
      // Si Stripe échoue ici, rien n'est effacé : on ne laisse pas courir un
      // abonnement sans compte.
      for (const abonnement of (await abonnementsOuverts(profil.stripeCustomerId, stripe)) ?? []) {
        await stripe.subscriptions.cancel(abonnement.id);
      }
    }
    await profils.supprimer(utilisateur.id);
    await auth.supprimerUtilisateur(utilisateur.id);
    return repondre(res, 200, { supprime: true });
  };
}

/**
 * POST /api/quiz-commence {galopId, periode, questions} : décompte un quiz
 * du mois, dès la première réponse, et crée le quiz en cours
 * (profils/{uid}/enCours/{galopId}) pour pouvoir le reprendre sur n'importe
 * quel appareil. Le compteur est dans le profil (champ `quotas`), que l'app
 * ne peut pas écrire. → 200 {restants} | 403 {erreur: 'quota_atteint'}
 */
export function creerDebutQuiz({ stripe, auth, profils, env, maintenant = () => new Date() }) {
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
    if (!galopValide(corps?.galopId)) return repondre(res, 400, { erreur: 'galop_inconnu' });
    const debut = lireDebutQuiz(corps);
    if (!debut) return repondre(res, 400, { erreur: 'quiz_invalide' });

    const date = maintenant();
    const mois = moisDe(date);

    // Période payée dépassée : le renouvellement ou la fin n'a pas été
    // enregistré (webhook manqué). On relit Stripe avant de décompter ; si
    // Stripe ne répond pas, l'élève garde l'offre connue.
    const connu = await profils.lire(utilisateur.id);
    if (offreDepassee(connu, date.getTime())) {
      await relireOffre(connu, { stripe, profils, env }).catch((e) => console.error('[equitools-galop] relecture de l’offre', e));
    }

    const resultat = await profils.decompterQuiz(
      utilisateur.id,
      (profil) => decompter(profil, debut.galopId, mois, { examen: debut.examen }),
      debut.chrono ? null : nouveauQuizEnCours(debut, date),
    );
    if (!resultat) return repondre(res, 404, { erreur: 'profil_absent' });
    if (resultat.offreInsuffisante) {
      return repondre(res, 403, { erreur: 'offre_insuffisante', message: 'L’examen blanc est inclus dans les offres Medium et Premium.' });
    }
    if (!resultat.autorise) return repondre(res, 403, { erreur: 'quota_atteint', limite: resultat.limite });
    return repondre(res, 200, { restants: resultat.restants, limite: resultat.limite, mois });
  };
}

/**
 * POST /api/statistiques {galopId, reponses: [{id, correcte}]} : à la fin
 * d'un quiz, compte anonymement les réponses de chaque question écrite
 * (aucun identifiant d'élève n'est gardé). Sert à repérer les questions
 * mal comprises dans l'administration.
 */
export function creerStatistiques({ auth, stats }) {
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
    const lu = lireStatistiques(corps);
    if (!lu) return repondre(res, 400, { erreur: 'statistiques_invalides' });
    await stats.ajouter(lu.galopId, lu.reponses);
    return repondre(res, 200, { ok: true });
  };
}

/**
 * POST /api/admin {action, ...} : administration, réservée aux comptes
 * listés dans ADMIN_UIDS (même principe qu'EquiTools Dressage).
 *   moi                                   → { admin }
 *   statsQuestions {galopId}              → { questions: [{id, vues, ratees, taux}] }
 *   statutsLister {galopId}               → { statuts: {id: statut} }
 *   statutsDefinir {galopId, statuts}     → publication sans nouvelle version de l'app
 *   diagnosticPaiement                    → { mode, points, dernier, dernierApplique }
 *   resume                                → { comptes, gratuit, medium, premium, vie }
 *   vieLister                             → { comptes: [{uid, email}], attendu }
 *   vieAccorder {email, confirmer?} / vieRetirer {email}
 *   promoLister                           → { codes }
 *   promoCreer {code, pourcentage, duree, mois?, expire?, maxUtilisations?}
 *   promoActiver {id, actif}
 *   journalLister                         → { entrees }
 * Chaque modification est inscrite dans la collection admin_journal.
 */
export function creerAdmin({ auth, profils, journal, stripe, suivi, stats, statuts, corrections, env, maintenant = () => Date.now() }) {
  return async (req, res) => {
    if (req.method !== 'POST') return repondre(res, 405, { erreur: 'methode' });
    const utilisateur = await utilisateurConnecte(req, auth);
    if (!utilisateur) return repondre(res, 401, { erreur: 'non_connecte' });

    let corps;
    try {
      corps = (await lireJson(req)) ?? {};
    } catch {
      return repondre(res, 400, { erreur: 'corps_invalide' });
    }
    const admin = estAdmin(utilisateur, env.ADMIN_UIDS);
    if (corps.action === 'moi') return repondre(res, 200, { admin });
    if (!admin) return repondre(res, 403, { erreur: 'reserve_admin', message: 'Accès réservé aux administrateurs.' });

    const noter = (action, cible) =>
      journal
        .ajouter({ date: maintenant(), admin: utilisateur.id, action, cible: cible ?? null })
        .catch((e) => console.error('admin : journal', e));

    switch (corps.action) {
      case 'resume':
        return repondre(res, 200, await profils.compter());

      case 'diagnosticPaiement':
        return repondre(res, 200, await diagnostiquerPaiement({ stripe, env, suivi, req }));

      case 'vieLister': {
        const comptes = await Promise.all(
          (await profils.listerVie()).map(async (p) => ({
            uid: p.id,
            email: (await auth.emailDe(p.id)) ?? '(compte introuvable)',
          })),
        );
        return repondre(res, 200, { comptes, attendu: NB_VIE_ATTENDU });
      }

      case 'vieAccorder':
      case 'vieRetirer': {
        if (!emailValide(corps.email)) return repondre(res, 400, { erreur: 'email_invalide', message: 'Adresse e-mail invalide.' });
        const cible = await auth.trouverParEmail(corps.email.trim());
        if (!cible) {
          return repondre(res, 404, {
            erreur: 'compte_introuvable',
            message: "Aucun compte avec cette adresse. La personne doit d'abord créer son compte dans l'app.",
          });
        }
        const profil = await profils.lire(cible.id);
        if (!profil) return repondre(res, 404, { erreur: 'profil_absent', message: 'Ce compte n’a pas encore de profil Galop.' });
        const accorder = corps.action === 'vieAccorder';
        if (accorder && corps.confirmer !== true && profil.vie !== true) {
          const deja = await profils.listerVie();
          if (deja.length >= NB_VIE_ATTENDU) {
            return repondre(res, 409, {
              erreur: 'limite',
              message: `${deja.length} comptes ont déjà le Premium à vie (attendu : ${NB_VIE_ATTENDU}).`,
            });
          }
        }
        if ((profil.vie === true) === accorder) return repondre(res, 200, { ok: true, change: false });
        await profils.maj(cible.id, { vie: accorder });
        await noter(accorder ? 'vie_accorder' : 'vie_retirer', corps.email.trim());
        return repondre(res, 200, { ok: true, change: true });
      }

      case 'promoLister': {
        const page = await stripe.promotionCodes.list({ limit: 100, expand: ['data.promotion.coupon'] });
        return repondre(res, 200, { codes: page.data.filter(estCodeGalop).map(vuePromo) });
      }

      case 'promoCreer': {
        const v = validerCodePromo(corps, maintenant());
        if (v.erreur) return repondre(res, 400, { erreur: 'saisie', message: v.erreur });
        const coupon = await stripe.coupons.create(v.coupon);
        try {
          await stripe.promotionCodes.create({ promotion: { type: 'coupon', coupon: coupon.id }, ...v.code });
        } catch (e) {
          await stripe.coupons.del(coupon.id).catch(() => {});
          if (e?.code === 'resource_already_exists') {
            return repondre(res, 409, { erreur: 'code_existe', message: 'Ce code existe déjà chez Stripe.' });
          }
          throw e;
        }
        await noter('promo_creer', `${v.code.code} -${v.coupon.percent_off} %`);
        return repondre(res, 200, { ok: true });
      }

      case 'promoActiver': {
        const id = String(corps.id ?? '');
        if (!id.startsWith('promo_')) return repondre(res, 400, { erreur: 'saisie', message: 'Code introuvable.' });
        await stripe.promotionCodes.update(id, { active: corps.actif === true });
        await noter(corps.actif === true ? 'promo_activer' : 'promo_desactiver', id);
        return repondre(res, 200, { ok: true });
      }

      case 'revenus': {
        // Factures payées depuis le début du mois (heure de Paris).
        const depuis = debutDuMoisParis(new Date(maintenant()));
        const factures = [];
        for await (const f of stripe.invoices.list({ status: 'paid', created: { gte: depuis }, limit: 100 })) {
          factures.push(f);
          if (factures.length >= 5000) break;
        }
        const abonnes = { medium: 0, premium: 0 };
        for await (const a of stripe.subscriptions.list({ status: 'active', limit: 100 })) {
          const niveau = niveauDepuisPrix(a.items?.data?.[0]?.price?.id, env);
          if (niveau) abonnes[niveau] += 1;
        }
        return repondre(res, 200, {
          ...resumerRevenus(factures, (prix) => niveauDepuisPrix(prix, env)),
          abonnesActifs: abonnes,
          depuis: new Date(depuis * 1000).toISOString(),
          modeTest: String(env.STRIPE_SECRET_KEY ?? '').startsWith('sk_test_'),
        });
      }

      case 'statsQuestions': {
        if (!galopValide(corps.galopId)) return repondre(res, 400, { erreur: 'saisie', message: 'Galop inconnu.' });
        return repondre(res, 200, { questions: plusRatees(await stats.lire(corps.galopId)) });
      }

      case 'statutsLister': {
        if (!galopValide(corps.galopId)) return repondre(res, 400, { erreur: 'saisie', message: 'Galop inconnu.' });
        return repondre(res, 200, { statuts: await statuts.lire(corps.galopId) });
      }

      case 'statutsDefinir': {
        const v = validerStatuts(corps);
        if (v.erreur) return repondre(res, 400, { erreur: 'saisie', message: v.erreur });
        await statuts.definir(v.galopId, v.statuts);
        const ids = Object.keys(v.statuts);
        const resume = ids.length === 1 ? `${ids[0]} → ${v.statuts[ids[0]]}` : `${ids.length} contenus (${v.galopId})`;
        await noter('statuts', resume);
        return repondre(res, 200, { ok: true, nombre: ids.length });
      }

      case 'correctionsLister': {
        if (!galopValide(corps.galopId)) return repondre(res, 400, { erreur: 'saisie', message: 'Galop inconnu.' });
        return repondre(res, 200, { corrections: await corrections.lire(corps.galopId) });
      }

      case 'questionCorriger': {
        const v = validerCorrection(corps);
        if (v.erreur) return repondre(res, 400, { erreur: 'saisie', message: v.erreur });
        const existantes = await corrections.lire(v.galopId);
        // Corriger une question ajoutée en ligne : on modifie la question elle-même.
        const valeur = existantes[v.id]?.nouvelle === true ? { ...existantes[v.id], ...v.champs } : { ...(existantes[v.id] ?? {}), ...v.champs };
        await corrections.definir(v.galopId, v.id, valeur);
        await noter('correction', v.id);
        return repondre(res, 200, { ok: true });
      }

      case 'questionAjouter': {
        const v = validerNouvelleQuestion(corps);
        if (v.erreur) return repondre(res, 400, { erreur: 'saisie', message: v.erreur });
        await corrections.definir(v.galopId, v.id, v.question);
        await noter('ajout', v.id);
        return repondre(res, 200, { ok: true, id: v.id });
      }

      case 'correctionAnnuler': {
        if (!galopValide(corps.galopId) || typeof corps.id !== 'string') {
          return repondre(res, 400, { erreur: 'saisie', message: 'Galop ou question inconnus.' });
        }
        await corrections.supprimer(corps.galopId, corps.id);
        await noter('correction_annulee', corps.id);
        return repondre(res, 200, { ok: true });
      }

      case 'journalLister':
        return repondre(res, 200, { entrees: await journal.lister(100) });

      default:
        return repondre(res, 400, { erreur: 'action_inconnue', message: 'Action inconnue.' });
    }
  };
}
