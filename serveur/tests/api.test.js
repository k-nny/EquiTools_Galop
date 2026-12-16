import assert from 'node:assert/strict';
import { Readable } from 'node:stream';
import { describe, it } from 'node:test';

import Stripe from 'stripe';

import { planDepuisAbonnement } from '../abonnement.js';
import { estAdmin, validerCodePromo, vuePromo } from '../admin.js';
import { debutDuMoisParis, plusRatees, resumerRevenus, validerCorrection, validerNouvelleQuestion } from '../contenu.js';
import {
  creerAdmin,
  creerCheckout,
  creerDebutQuiz,
  creerPortail,
  creerStatistiques,
  creerSuppressionCompte,
  creerSynchronisation,
  creerWebhook,
} from '../handlers.js';
import { niveauDepuisPrix, prixPour } from '../offres.js';
import { decompter, lireDebutQuiz, moisDe, nouveauQuizEnCours } from '../quota.js';

const env = {
  STRIPE_PRICE_MEDIUM_MENSUEL: 'price_mm',
  STRIPE_PRICE_MEDIUM_ANNUEL: 'price_ma',
  STRIPE_PRICE_PREMIUM_MENSUEL: 'price_pm',
  STRIPE_PRICE_PREMIUM_ANNUEL: 'price_pa',
  STRIPE_WEBHOOK_SECRET: 'whsec_test',
  APP_URL: 'https://galop.example',
};

// ---------------------------------------------------------------------------
// Faux Firebase (auth + profils), faux Stripe, fausses requêtes
// ---------------------------------------------------------------------------

function fauxAuth(utilisateur = null) {
  const supprimes = [];
  return {
    supprimes,
    verifierJeton: async (jeton) => (jeton === 'jeton-valide' ? utilisateur : null),
    supprimerUtilisateur: async (uid) => {
      supprimes.push(uid);
    },
  };
}

function fauxProfils(initial = {}) {
  const docs = structuredClone(initial);
  return {
    docs,
    lire: async (uid) => (docs[uid] ? { id: uid, ...docs[uid] } : null),
    maj: async (uid, champs) => {
      docs[uid] = { ...(docs[uid] ?? {}), ...champs };
    },
    trouverParClient: async (clientId) => {
      const entree = Object.entries(docs).find(([, d]) => d.stripeCustomerId === clientId);
      return entree ? { id: entree[0], ...entree[1] } : null;
    },
    supprimer: async (uid) => {
      delete docs[uid];
    },
    enCours: {},
    decompterQuiz: async function (uid, calcul, enCours) {
      if (!docs[uid]) return null;
      const resultat = calcul(structuredClone(docs[uid]));
      if (resultat.autorise) {
        docs[uid] = { ...docs[uid], quotas: resultat.quotas };
        if (enCours) this.enCours[`${uid}/${enCours.galopId}`] = enCours;
      }
      return resultat;
    },
  };
}

function fauxStripe({ abonnements = {} } = {}) {
  const appels = [];
  const vraiStripe = new Stripe('sk_test_faux');
  return {
    appels,
    customers: {
      create: async (params) => {
        appels.push({ op: 'customers.create', params });
        return { id: 'cus_nouveau' };
      },
    },
    checkout: {
      sessions: {
        create: async (params) => {
          appels.push({ op: 'checkout.create', params });
          return { url: 'https://checkout.stripe.test/s' };
        },
      },
    },
    billingPortal: {
      sessions: {
        create: async (params) => {
          appels.push({ op: 'portail.create', params });
          return { url: 'https://billing.stripe.test/p' };
        },
      },
    },
    subscriptions: {
      retrieve: async (id) => structuredClone(abonnements[id]),
      cancel: async (id) => {
        appels.push({ op: 'subscriptions.cancel', id });
        return { id, status: 'canceled' };
      },
    },
    // Vraie vérification de signature Stripe.
    webhooks: vraiStripe.webhooks,
  };
}

function requete({ methode = 'POST', corps, jeton, entetes = {} } = {}) {
  const brut = corps === undefined ? '' : typeof corps === 'string' ? corps : JSON.stringify(corps);
  const req = Readable.from([Buffer.from(brut)]);
  req.method = methode;
  req.headers = { ...(jeton ? { authorization: `Bearer ${jeton}` } : {}), ...entetes };
  return req;
}

function reponse() {
  return {
    statusCode: 0,
    entetes: {},
    corps: null,
    setHeader(nom, valeur) {
      this.entetes[nom.toLowerCase()] = valeur;
    },
    end(texte) {
      this.corps = JSON.parse(texte);
    },
  };
}

function abonnement({ id = 'sub_1', statut = 'active', prix = 'price_pm', userId = 'u1', client = 'cus_1' } = {}) {
  return {
    id,
    object: 'subscription',
    status: statut,
    customer: client,
    metadata: userId ? { user_id: userId } : {},
    items: { data: [{ price: { id: prix }, current_period_end: 1798761600 }] },
  };
}

function evenementSigne(type, objet) {
  const charge = JSON.stringify({ id: 'evt_1', type, data: { object: objet } });
  const signature = Stripe.webhooks.generateTestHeaderString({ payload: charge, secret: env.STRIPE_WEBHOOK_SECRET });
  return { charge, signature };
}

async function envoyerWebhook(deps, type, objet) {
  const { charge, signature } = evenementSigne(type, objet);
  const res = reponse();
  await creerWebhook({ env, ...deps })(requete({ corps: charge, entetes: { 'stripe-signature': signature } }), res);
  return res;
}

const kenny = { id: 'u1', email: 'kenny@example.com' };

// ---------------------------------------------------------------------------

describe('Offres', () => {
  it('associe chaque niveau et période à son prix', () => {
    assert.deepEqual(prixPour('medium', 'mensuel', env), { prix: 'price_mm' });
    assert.deepEqual(prixPour('premium', 'annuel', env), { prix: 'price_pa' });
  });

  it('refuse un niveau inconnu, y compris le gratuit', () => {
    assert.equal(prixPour('gratuit', 'mensuel', env).erreur, 'offre_inconnue');
    assert.equal(prixPour('premium', 'hebdo', env).erreur, 'offre_inconnue');
  });

  it('signale un prix non configuré', () => {
    assert.equal(prixPour('medium', 'mensuel', {}).erreur, 'prix_non_configure');
  });

  it('retrouve le niveau depuis un prix', () => {
    assert.equal(niveauDepuisPrix('price_ma', env), 'medium');
    assert.equal(niveauDepuisPrix('price_inconnu', env), null);
  });
});

describe('Plan depuis un abonnement Stripe', () => {
  it('actif → niveau du prix et fin de période', () => {
    const plan = planDepuisAbonnement(abonnement(), env);
    assert.equal(plan.plan, 'premium');
    assert.equal(plan.planFinLe, new Date(1798761600 * 1000).toISOString());
  });

  it('impayé ou annulé → gratuit', () => {
    for (const statut of ['canceled', 'incomplete', 'unpaid', 'incomplete_expired']) {
      assert.equal(planDepuisAbonnement(abonnement({ statut }), env).plan, 'gratuit', statut);
    }
  });

  it('prix inconnu → gratuit, jamais un niveau payant par défaut', () => {
    assert.equal(planDepuisAbonnement(abonnement({ prix: 'price_pirate' }), env).plan, 'gratuit');
  });
});

describe('/api/checkout', () => {
  it('refuse sans connexion ou avec un jeton invalide', async () => {
    const handler = creerCheckout({ stripe: fauxStripe(), auth: fauxAuth(kenny), profils: fauxProfils(), env });
    const res = reponse();
    await handler(requete({ corps: { niveau: 'premium', periode: 'mensuel' } }), res);
    assert.equal(res.statusCode, 401);
    const res2 = reponse();
    await handler(requete({ jeton: 'faux', corps: { niveau: 'premium', periode: 'mensuel' } }), res2);
    assert.equal(res2.statusCode, 401);
  });

  it('refuse une méthode autre que POST', async () => {
    const handler = creerCheckout({ stripe: fauxStripe(), auth: fauxAuth(kenny), profils: fauxProfils(), env });
    const res = reponse();
    await handler(requete({ methode: 'GET' }), res);
    assert.equal(res.statusCode, 405);
  });

  it('refuse une offre inconnue', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    const res = reponse();
    await creerCheckout({ stripe: fauxStripe(), auth: fauxAuth(kenny), profils, env })(
      requete({ jeton: 'jeton-valide', corps: { niveau: 'premium', periode: 'a_vie' } }),
      res,
    );
    assert.equal(res.statusCode, 400);
  });

  it('crée le client Stripe puis la session de paiement, sans toucher au plan', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    const stripe = fauxStripe();
    const res = reponse();
    await creerCheckout({ stripe, auth: fauxAuth(kenny), profils, env })(
      requete({ jeton: 'jeton-valide', corps: { niveau: 'medium', periode: 'annuel' } }),
      res,
    );
    assert.equal(res.statusCode, 200);
    assert.equal(res.corps.url, 'https://checkout.stripe.test/s');
    assert.equal(profils.docs.u1.stripeCustomerId, 'cus_nouveau');
    assert.equal(profils.docs.u1.plan, 'gratuit', 'le plan ne change qu’au webhook');
    const session = stripe.appels.find((a) => a.op === 'checkout.create').params;
    assert.equal(session.mode, 'subscription');
    assert.deepEqual(session.line_items, [{ price: 'price_ma', quantity: 1 }]);
    assert.equal(session.client_reference_id, 'u1');
    assert.equal(session.success_url, 'https://galop.example/?paiement=ok');
  });

  it('déjà abonné : envoie vers le portail au lieu d’un 2e abonnement', async () => {
    const profils = fauxProfils({ u1: { plan: 'medium', stripeCustomerId: 'cus_1', stripeSubscriptionId: 'sub_1' } });
    const stripe = fauxStripe();
    const res = reponse();
    await creerCheckout({ stripe, auth: fauxAuth(kenny), profils, env })(
      requete({ jeton: 'jeton-valide', corps: { niveau: 'premium', periode: 'mensuel' } }),
      res,
    );
    assert.equal(res.corps.portail, true);
    assert.equal(stripe.appels.some((a) => a.op === 'checkout.create'), false);
  });
});

describe('/api/webhook', () => {
  it('rejette un événement non signé ou mal signé', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    const { charge } = evenementSigne('customer.subscription.updated', abonnement());
    const res = reponse();
    await creerWebhook({ stripe: fauxStripe(), profils, env })(
      requete({ corps: charge, entetes: { 'stripe-signature': 't=1,v1=faux' } }),
      res,
    );
    assert.equal(res.statusCode, 400);
    assert.equal(profils.docs.u1.plan, 'gratuit');
  });

  it('paiement terminé → le profil passe au niveau payé', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    const stripe = fauxStripe({ abonnements: { sub_1: abonnement({ prix: 'price_mm', userId: null }) } });
    const res = await envoyerWebhook({ stripe, profils }, 'checkout.session.completed', {
      object: 'checkout.session',
      mode: 'subscription',
      subscription: 'sub_1',
      client_reference_id: 'u1',
    });
    assert.equal(res.statusCode, 200);
    assert.equal(profils.docs.u1.plan, 'medium');
    assert.equal(profils.docs.u1.stripeSubscriptionId, 'sub_1');
    assert.ok(profils.docs.u1.planFinLe);
  });

  it('retrouve le profil par le client Stripe si l’abonnement n’a pas d’utilisateur', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit', stripeCustomerId: 'cus_1' } });
    await envoyerWebhook({ stripe: fauxStripe(), profils }, 'customer.subscription.updated', abonnement({ userId: null }));
    assert.equal(profils.docs.u1.plan, 'premium');
  });

  it('changement d’offre dans le portail → nouveau niveau', async () => {
    const profils = fauxProfils({ u1: { plan: 'medium', stripeSubscriptionId: 'sub_1', stripeCustomerId: 'cus_1' } });
    await envoyerWebhook({ stripe: fauxStripe(), profils }, 'customer.subscription.updated', abonnement({ prix: 'price_pa' }));
    assert.equal(profils.docs.u1.plan, 'premium');
  });

  it('abonnement résilié → retour au gratuit', async () => {
    const profils = fauxProfils({ u1: { plan: 'premium', stripeSubscriptionId: 'sub_1', stripeCustomerId: 'cus_1' } });
    await envoyerWebhook({ stripe: fauxStripe(), profils }, 'customer.subscription.deleted', abonnement({ statut: 'canceled' }));
    assert.equal(profils.docs.u1.plan, 'gratuit');
    assert.equal(profils.docs.u1.stripeSubscriptionId, null);
  });

  it('la résiliation d’un ancien abonnement n’efface pas le nouveau', async () => {
    const profils = fauxProfils({ u1: { plan: 'premium', stripeSubscriptionId: 'sub_2', stripeCustomerId: 'cus_1' } });
    await envoyerWebhook(
      { stripe: fauxStripe(), profils },
      'customer.subscription.deleted',
      abonnement({ id: 'sub_1', statut: 'canceled' }),
    );
    assert.equal(profils.docs.u1.plan, 'premium');
    assert.equal(profils.docs.u1.stripeSubscriptionId, 'sub_2');
  });

  it('ignore les autres événements', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    const res = await envoyerWebhook({ stripe: fauxStripe(), profils }, 'invoice.paid', { object: 'invoice' });
    assert.equal(res.corps.ignore, 'invoice.paid');
    assert.equal(profils.docs.u1.plan, 'gratuit');
  });
});

describe('/api/portail et /api/supprimer-compte', () => {
  it('portail : refusé sans abonnement', async () => {
    const res = reponse();
    await creerPortail({ stripe: fauxStripe(), auth: fauxAuth(kenny), profils: fauxProfils({ u1: { plan: 'gratuit' } }), env })(
      requete({ jeton: 'jeton-valide' }),
      res,
    );
    assert.equal(res.statusCode, 400);
  });

  it('suppression : résilie l’abonnement, supprime le profil puis le compte', async () => {
    const profils = fauxProfils({ u1: { plan: 'premium', stripeSubscriptionId: 'sub_1', stripeCustomerId: 'cus_1' } });
    const stripe = fauxStripe();
    const auth = fauxAuth(kenny);
    const res = reponse();
    await creerSuppressionCompte({ stripe, auth, profils, env })(requete({ jeton: 'jeton-valide' }), res);
    assert.equal(res.statusCode, 200);
    assert.ok(stripe.appels.some((a) => a.op === 'subscriptions.cancel' && a.id === 'sub_1'));
    assert.equal(profils.docs.u1, undefined);
    assert.deepEqual(auth.supprimes, ['u1']);
  });

  it('suppression : refusée sans connexion', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    const res = reponse();
    await creerSuppressionCompte({ stripe: fauxStripe(), auth: fauxAuth(kenny), profils, env })(requete({}), res);
    assert.equal(res.statusCode, 401);
    assert.ok(profils.docs.u1);
  });
});

describe('Quota de quiz (/api/quiz-commence)', () => {
  const decembre = () => new Date('2026-12-01T10:00:00Z');

  const questions = Array.from({ length: 20 }, (_, i) => `g1-q${i}`);

  async function commencer(profils, galopId = 'cavalier-1', jeton = 'jeton-valide', corps = {}) {
    const res = reponse();
    await creerDebutQuiz({ auth: fauxAuth(kenny), profils, maintenant: decembre })(
      requete({ jeton, corps: { galopId, periode: 47, questions, ...corps } }),
      res,
    );
    return res;
  }

  it('mois à l’heure de Paris', () => {
    assert.equal(moisDe(new Date('2026-11-30T23:30:00Z')), '2026-12');
    assert.equal(moisDe(new Date('2026-12-15T12:00:00Z')), '2026-12');
  });

  it('Gratuit : un quiz par Galop et par mois, puis refus', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    const premier = await commencer(profils);
    assert.equal(premier.statusCode, 200);
    assert.equal(premier.corps.restants, 0);
    assert.deepEqual(profils.docs.u1.quotas, { '2026-12': { 'cavalier-1': 1 } });
    const second = await commencer(profils);
    assert.equal(second.statusCode, 403);
    assert.equal(second.corps.erreur, 'quota_atteint');
    assert.equal(profils.docs.u1.quotas['2026-12']['cavalier-1'], 1);
  });

  it('chaque Galop a son propre compteur', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    await commencer(profils, 'cavalier-1');
    assert.equal((await commencer(profils, 'cavalier-2')).statusCode, 200);
  });

  it('Medium : trois quiz ; Premium : illimité', async () => {
    const medium = fauxProfils({ u1: { plan: 'medium' } });
    for (let i = 0; i < 3; i++) assert.equal((await commencer(medium)).statusCode, 200);
    assert.equal((await commencer(medium)).statusCode, 403);
    const premium = fauxProfils({ u1: { plan: 'premium' } });
    for (let i = 0; i < 10; i++) assert.equal((await commencer(premium)).statusCode, 200);
    assert.equal((await commencer(premium)).corps.restants, null);
  });

  it('un nouveau mois remet à zéro et efface les anciens mois', () => {
    const r = decompter({ plan: 'gratuit', quotas: { '2026-11': { 'cavalier-1': 1 } } }, 'cavalier-1', '2026-12');
    assert.equal(r.autorise, true);
    assert.deepEqual(r.quotas, { '2026-12': { 'cavalier-1': 1 } });
  });

  it('l’examen blanc est refusé en Gratuit, accepté en Medium et Premium à vie', () => {
    const gratuit = decompter({ plan: 'gratuit' }, 'cavalier-1', '2026-12', { examen: true });
    assert.equal(gratuit.autorise, false);
    assert.equal(gratuit.offreInsuffisante, true);
    assert.equal(decompter({ plan: 'medium' }, 'cavalier-1', '2026-12', { examen: true }).autorise, true);
    assert.equal(decompter({ plan: 'gratuit', vie: true }, 'cavalier-1', '2026-12', { examen: true }).autorise, true);
    // Un examen compte comme un quiz du mois.
    assert.deepEqual(decompter({ plan: 'medium' }, 'cavalier-1', '2026-12', { examen: true }).quotas, { '2026-12': { 'cavalier-1': 1 } });
  });

  it('un plan inconnu compte comme Gratuit', () => {
    const r = decompter({ plan: 'vip', quotas: { '2026-12': { 'cavalier-1': 1 } } }, 'cavalier-1', '2026-12');
    assert.equal(r.autorise, false);
  });

  it('crée le quiz en cours, à reprendre sur n’importe quel appareil', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    await commencer(profils);
    assert.deepEqual(profils.enCours['u1/cavalier-1'], {
      galopId: 'cavalier-1',
      periode: 47,
      questions,
      reponses: {},
      misAJourLe: '2026-12-01T10:00:00.000Z',
    });
  });

  it('défi chrono : décompté comme un quiz, sans quiz en cours à reprendre', async () => {
    const profils = fauxProfils({ u1: { plan: 'medium' } });
    const res = await commencer(profils, 'cavalier-1', 'jeton-valide', { chrono: true });
    assert.equal(res.statusCode, 200);
    assert.deepEqual(profils.enCours, {});
    assert.deepEqual(profils.docs.u1.quotas, { '2026-12': { 'cavalier-1': 1 } });
  });

  it('pas de quiz en cours si le quota est atteint', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit', quotas: { '2026-12': { 'cavalier-1': 1 } } } });
    assert.equal((await commencer(profils)).statusCode, 403);
    assert.deepEqual(profils.enCours, {});
  });

  it('refuse un quiz mal formé', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    for (const corps of [{ periode: -1 }, { periode: 1.5 }, { questions: [] }, { questions: ['a', 'a'] }, { questions: [3] }]) {
      assert.equal((await commencer(profils, 'cavalier-1', 'jeton-valide', corps)).statusCode, 400, JSON.stringify(corps));
    }
    assert.equal(profils.docs.u1.quotas, undefined);
  });

  it('refusé sans connexion, avec un Galop inconnu ou sans profil', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    assert.equal((await commencer(profils, 'cavalier-1', 'mauvais')).statusCode, 401);
    assert.equal((await commencer(profils, 'galop-9')).statusCode, 400);
    assert.equal((await commencer(fauxProfils({}))).statusCode, 404);
  });
});

describe('Clé privée Firebase collée dans Vercel', async () => {
  const { generateKeyPairSync, createPrivateKey } = await import('node:crypto');
  const { normaliserClePrivee } = await import('../cle_privee.js');
  const pem = generateKeyPairSync('rsa', { modulusLength: 2048 }).privateKey.export({ type: 'pkcs8', format: 'pem' });
  const echappee = pem.replace(/\n/g, '\\n');
  const variantes = {
    'telle quelle': pem,
    'avec des \\n': echappee,
    'entre guillemets': `"${echappee}"`,
    'avec des \\\\n': echappee.replace(/\\n/g, '\\\\n'),
    'fins de ligne Windows': pem.replace(/\n/g, '\r\n'),
    'fichier JSON entier': JSON.stringify({ type: 'service_account', private_key: pem }),
    'sur une seule ligne': pem.replace(/\n/g, ' '),
  };
  for (const [nom, valeur] of Object.entries(variantes)) {
    it(`acceptée ${nom}`, () => {
      assert.doesNotThrow(() => createPrivateKey(normaliserClePrivee(valeur)));
    });
  }
  it('message clair, sans la clé, si elle est inutilisable', () => {
    assert.throws(() => normaliserClePrivee('n’importe quoi'), /FIREBASE_PRIVATE_KEY mal formée/);
  });
});

describe('Administration (/api/admin)', () => {
  const admin = { id: 'admin1', email: 'kenny@galop.fr' };
  const envAdmin = { ...env, ADMIN_UIDS: ' autre , admin1 ' };
  const comptes = { 'a@b.fr': 'u1', 'c@d.fr': 'u2', 'e@f.fr': 'u3', 'g@h.fr': 'u4' };

  function deps(profilsInitiaux = {}, { utilisateur = admin } = {}) {
    const entrees = [];
    const codes = [];
    const coupons = [];
    return {
      entrees,
      codes,
      coupons,
      auth: {
        ...fauxAuth(utilisateur),
        trouverParEmail: async (email) => (comptes[email] ? { id: comptes[email], email } : null),
        emailDe: async (uid) => Object.entries(comptes).find(([, id]) => id === uid)?.[0] ?? null,
      },
      profils: Object.assign(fauxProfils(profilsInitiaux), {
        listerVie: async function () {
          return Object.entries(this.docs)
            .filter(([, d]) => d.vie === true)
            .map(([id, d]) => ({ id, ...d }));
        },
        compter: async () => ({ comptes: 0, gratuit: 0, medium: 0, premium: 0, vie: 0 }),
      }),
      journal: { ajouter: async (e) => entrees.push(e), lister: async () => entrees },
      stripe: {
        coupons: {
          create: async (c) => (coupons.push(c), { id: `cpn_${coupons.length}`, ...c }),
          del: async (id) => coupons.splice(coupons.findIndex((c, i) => `cpn_${i + 1}` === id), 1),
        },
        promotionCodes: {
          create: async (p) => {
            if (codes.some((c) => c.code === p.code)) throw Object.assign(new Error('existe'), { code: 'resource_already_exists' });
            const c = { id: `promo_${codes.length + 1}`, active: true, times_redeemed: 0, ...p };
            codes.push(c);
            return c;
          },
          list: async () => ({
            data: [
              ...codes.map((c) => ({ ...c, promotion: { type: 'coupon', coupon: coupons[Number(c.promotion.coupon.slice(4)) - 1] } })),
              { id: 'promo_dressage', code: 'DRESSAGE', active: true, metadata: { app: 'equitools-dressage' }, promotion: {} },
            ],
          }),
          update: async (id, champs) => Object.assign(codes.find((c) => c.id === id), { active: champs.active }),
        },
      },
      env: envAdmin,
      maintenant: () => Date.parse('2026-12-01T10:00:00Z'),
    };
  }

  async function appeler(d, corps, jeton = 'jeton-valide') {
    const res = reponse();
    await creerAdmin(d)(requete({ jeton, corps }), res);
    return res;
  }

  it('reconnaît l’admin par son UID, jamais par l’e-mail', () => {
    assert.equal(estAdmin({ id: 'admin1' }, 'x, admin1'), true);
    assert.equal(estAdmin({ id: 'u1', email: 'kenny@galop.fr' }, 'admin1'), false);
    assert.equal(estAdmin({ id: 'admin1' }, undefined), false);
  });

  it('« moi » répond à tous ; le reste est refusé à un non-admin', async () => {
    const d = deps({}, { utilisateur: { id: 'u1', email: 'a@b.fr' } });
    assert.deepEqual((await appeler(d, { action: 'moi' })).corps, { admin: false });
    assert.equal((await appeler(d, { action: 'vieLister' })).statusCode, 403);
    assert.equal((await appeler(d, { action: 'promoCreer', code: 'X', pourcentage: 10 })).statusCode, 403);
    assert.equal((await appeler(d, { action: 'moi' }, 'mauvais')).statusCode, 401);
    assert.deepEqual((await appeler(deps(), { action: 'moi' })).corps, { admin: true });
  });

  it('Premium à vie : accordé, limité à 3 sans confirmation, retiré, journalisé', async () => {
    const d = deps({ u1: { plan: 'gratuit' }, u2: { plan: 'gratuit' }, u3: { plan: 'medium' }, u4: { plan: 'gratuit' } });
    for (const email of ['a@b.fr', 'c@d.fr', 'e@f.fr']) {
      assert.equal((await appeler(d, { action: 'vieAccorder', email })).statusCode, 200);
    }
    assert.equal(d.profils.docs.u1.vie, true);
    const limite = await appeler(d, { action: 'vieAccorder', email: 'g@h.fr' });
    assert.equal(limite.statusCode, 409);
    assert.equal(limite.corps.erreur, 'limite');
    assert.equal((await appeler(d, { action: 'vieAccorder', email: 'g@h.fr', confirmer: true })).statusCode, 200);
    const liste = await appeler(d, { action: 'vieLister' });
    assert.equal(liste.corps.comptes.length, 4);
    assert.equal(liste.corps.attendu, 3);
    await appeler(d, { action: 'vieRetirer', email: 'a@b.fr' });
    assert.equal(d.profils.docs.u1.vie, false);
    assert.deepEqual(d.entrees.map((e) => e.action), ['vie_accorder', 'vie_accorder', 'vie_accorder', 'vie_accorder', 'vie_retirer']);
    assert.equal(d.entrees[0].admin, 'admin1');
  });

  it('Premium à vie : compte inconnu ou e-mail invalide', async () => {
    const d = deps({});
    assert.equal((await appeler(d, { action: 'vieAccorder', email: 'inconnu@x.fr' })).statusCode, 404);
    assert.equal((await appeler(d, { action: 'vieAccorder', email: 'pas un mail' })).statusCode, 400);
  });

  it('Premium à vie : quiz illimités, et pas de paiement possible', async () => {
    assert.equal(decompter({ plan: 'gratuit', vie: true, quotas: { '2026-12': { 'cavalier-1': 50 } } }, 'cavalier-1', '2026-12').autorise, true);
    const res = reponse();
    const profils = fauxProfils({ u1: { plan: 'gratuit', vie: true } });
    await creerCheckout({ stripe: fauxStripe(), auth: fauxAuth(kenny), profils, env })(
      requete({ jeton: 'jeton-valide', corps: { niveau: 'medium', periode: 'mensuel' } }),
      res,
    );
    assert.equal(res.statusCode, 409);
    assert.equal(res.corps.erreur, 'premium_a_vie');
  });

  it('codes promo : création chez Stripe, doublon refusé, liste des codes Galop seulement', async () => {
    const d = deps();
    const cree = await appeler(d, { action: 'promoCreer', code: 'printemps-26', pourcentage: 20, duree: 'repeating', mois: 3, maxUtilisations: 50 });
    assert.equal(cree.statusCode, 200);
    assert.equal(d.codes[0].code, 'PRINTEMPS-26');
    assert.deepEqual(d.codes[0].promotion, { type: 'coupon', coupon: 'cpn_1' });
    assert.equal(d.codes[0].max_redemptions, 50);
    assert.equal(d.coupons[0].duration_in_months, 3);
    assert.equal((await appeler(d, { action: 'promoCreer', code: 'PRINTEMPS-26', pourcentage: 10 })).statusCode, 409);
    const liste = await appeler(d, { action: 'promoLister' });
    assert.deepEqual(liste.corps.codes.map((c) => c.code), ['PRINTEMPS-26']);
    assert.equal(liste.corps.codes[0].pourcentage, 20);
    await appeler(d, { action: 'promoActiver', id: 'promo_1', actif: false });
    assert.equal(d.codes[0].active, false);
    assert.deepEqual(d.entrees.map((e) => e.action), ['promo_creer', 'promo_desactiver']);
  });

  it('codes promo : saisies refusées', () => {
    const maintenant = Date.parse('2026-12-01T10:00:00Z');
    assert.ok(validerCodePromo({ code: 'a', pourcentage: 10 }, maintenant).erreur);
    assert.ok(validerCodePromo({ code: 'NOEL', pourcentage: 0 }, maintenant).erreur);
    assert.ok(validerCodePromo({ code: 'NOEL', pourcentage: 101 }, maintenant).erreur);
    assert.ok(validerCodePromo({ code: 'NOEL', pourcentage: 10, duree: 'repeating', mois: 40 }, maintenant).erreur);
    assert.ok(validerCodePromo({ code: 'NOEL', pourcentage: 10, expire: maintenant - 1 }, maintenant).erreur);
    const ok = validerCodePromo({ code: 'noel', pourcentage: 15, expire: maintenant + 86400000 }, maintenant);
    assert.equal(ok.code.expires_at, Math.floor((maintenant + 86400000) / 1000));
    assert.equal(vuePromo({ id: 'promo_1', code: 'NOEL', active: true, promotion: { coupon: { percent_off: 15 } } }).pourcentage, 15);
  });

  it('le paiement accepte les codes promo', async () => {
    const stripe = fauxStripe();
    const res = reponse();
    await creerCheckout({ stripe, auth: fauxAuth(kenny), profils: fauxProfils({ u1: { plan: 'gratuit' } }), env })(
      requete({ jeton: 'jeton-valide', corps: { niveau: 'medium', periode: 'mensuel' } }),
      res,
    );
    const session = stripe.appels.find((a) => a.op === 'checkout.create');
    assert.equal(session.params.allow_promotion_codes, true);
  });
});

// ---------------------------------------------------------------------------

describe('Statistiques anonymes et relecture (v11)', () => {
  function stockage() {
    const docs = {};
    return {
      docs,
      stats: {
        ajouter: async (galopId, reponses) => {
          const d = (docs[galopId] ??= {});
          for (const { id, correcte } of reponses) {
            const s = (d[id] ??= { vues: 0, ratees: 0 });
            s.vues += 1;
            if (!correcte) s.ratees += 1;
          }
        },
        lire: async (galopId) => docs[galopId] ?? {},
      },
      statuts: {
        valeurs: {},
        definir: async function (galopId, v) {
          this.valeurs[galopId] = { ...(this.valeurs[galopId] ?? {}), ...v };
        },
        lire: async function (galopId) {
          return this.valeurs[galopId] ?? {};
        },
      },
    };
  }

  async function statistiques(d, corps, jeton = 'jeton-valide') {
    const res = reponse();
    await creerStatistiques({ auth: fauxAuth(kenny), stats: d.stats })(requete({ jeton, corps }), res);
    return res;
  }

  it('compte vues et erreurs, sans identifiant d’élève', async () => {
    const d = stockage();
    const corps = { galopId: 'cavalier-3', reponses: [{ id: 'g3-ganache', correcte: false }, { id: 'g3-jarret', correcte: true }] };
    assert.equal((await statistiques(d, corps)).statusCode, 200);
    await statistiques(d, corps);
    assert.deepEqual(d.docs['cavalier-3']['g3-ganache'], { vues: 2, ratees: 2 });
    assert.deepEqual(d.docs['cavalier-3']['g3-jarret'], { vues: 2, ratees: 0 });
    assert.equal(JSON.stringify(d.docs).includes('u1'), false);
  });

  it('refuse les envois invalides ou anonymes', async () => {
    const d = stockage();
    assert.equal((await statistiques(d, { galopId: 'cavalier-3', reponses: [{ id: 'g3-x', correcte: true }] }, 'mauvais')).statusCode, 401);
    assert.equal((await statistiques(d, { galopId: 'cavalier-3', reponses: [{ id: 'g4-autre-galop', correcte: true }] })).statusCode, 400);
    assert.equal((await statistiques(d, { galopId: 'cavalier-3', reponses: [{ id: 'auto-carriere-1', correcte: true }] })).statusCode, 400);
    assert.equal((await statistiques(d, { galopId: 'cavalier-3', reponses: [] })).statusCode, 400);
    assert.equal((await statistiques(d, { galopId: 'cavalier-9', reponses: [{ id: 'g9-x', correcte: true }] })).statusCode, 400);
  });

  it('classe les questions les plus ratées (au moins 5 réponses)', () => {
    const liste = plusRatees({ 'g1-a': { vues: 10, ratees: 8 }, 'g1-b': { vues: 4, ratees: 4 }, 'g1-c': { vues: 20, ratees: 2 } });
    assert.deepEqual(liste.map((q) => q.id), ['g1-a', 'g1-c']);
    assert.equal(liste[0].taux, 80);
  });

  it('administration : statistiques, statuts publiés et journal', async () => {
    const d = stockage();
    const entrees = [];
    const admin = { id: 'admin1', email: 'k@g.fr' };
    const deps = {
      auth: fauxAuth(admin),
      profils: fauxProfils(),
      journal: { ajouter: async (e) => entrees.push(e), lister: async () => entrees },
      stripe: {},
      stats: d.stats,
      statuts: d.statuts,
      env: { ...env, ADMIN_UIDS: 'admin1' },
    };
    const appeler = async (corps) => {
      const res = reponse();
      await creerAdmin(deps)(requete({ jeton: 'jeton-valide', corps }), res);
      return res;
    };
    for (let i = 0; i < 5; i++) {
      await d.stats.ajouter('cavalier-1', [{ id: 'g1-pas', correcte: i > 2 }]);
    }
    const stats = await appeler({ action: 'statsQuestions', galopId: 'cavalier-1' });
    assert.deepEqual(stats.corps.questions, [{ id: 'g1-pas', vues: 5, ratees: 3, taux: 60 }]);

    const ok = await appeler({ action: 'statutsDefinir', galopId: 'cavalier-1', statuts: { 'g1-pas': 'publiee', 'g1-fiche-allures': 'relue' } });
    assert.equal(ok.statusCode, 200);
    assert.deepEqual((await appeler({ action: 'statutsLister', galopId: 'cavalier-1' })).corps.statuts, { 'g1-pas': 'publiee', 'g1-fiche-allures': 'relue' });
    assert.equal(entrees.at(-1).action, 'statuts');
    assert.equal((await appeler({ action: 'statutsDefinir', galopId: 'cavalier-1', statuts: { 'g1-pas': 'validee' } })).statusCode, 400);
    assert.equal((await appeler({ action: 'statutsDefinir', galopId: 'cavalier-1', statuts: { 'g2-x': 'publiee' } })).statusCode, 400);
  });

  it('examen blanc : le quiz en cours garde le mode examen', () => {
    const debut = lireDebutQuiz({ galopId: 'cavalier-2', periode: 3, questions: ['g2-a', 'g2-b'], examen: true });
    assert.equal(debut.examen, true);
    assert.equal(nouveauQuizEnCours(debut, new Date('2026-12-01T00:00:00Z')).examen, true);
    const normal = lireDebutQuiz({ galopId: 'cavalier-2', periode: 3, questions: ['g2-a'] });
    assert.equal('examen' in nouveauQuizEnCours(normal, new Date()), false);
  });
});

describe('Revenus du mois (admin, v12)', () => {
  it('additionne les factures payées, par offre, sans données personnelles', () => {
    const niveau = (prix) => ({ price_m: 'medium', price_p: 'premium' })[prix] ?? null;
    const r = resumerRevenus(
      [
        { status: 'paid', amount_paid: 199, currency: 'eur', lines: { data: [{ price: { id: 'price_m' } }] } },
        { status: 'paid', amount_paid: 3990, currency: 'eur', lines: { data: [{ price: { id: 'price_p' } }] } },
        { status: 'paid', amount_paid: 0, lines: { data: [] } },
        { status: 'open', amount_paid: 399 },
      ],
      niveau,
    );
    assert.deepEqual(r, { paiements: 2, totalCentimes: 4189, parOffre: { medium: 199, premium: 3990, autre: 0 }, devise: 'eur' });
  });

  it('début du mois à minuit, heure de Paris (hiver et été)', () => {
    assert.equal(new Date(debutDuMoisParis(new Date('2026-12-15T10:00:00Z')) * 1000).toISOString(), '2026-11-30T23:00:00.000Z');
    assert.equal(new Date(debutDuMoisParis(new Date('2026-07-15T10:00:00Z')) * 1000).toISOString(), '2026-06-30T22:00:00.000Z');
    // Le 1er à 0 h 30 à Paris est déjà le nouveau mois.
    assert.equal(new Date(debutDuMoisParis(new Date('2026-11-30T23:30:00Z')) * 1000).toISOString(), '2026-11-30T23:00:00.000Z');
  });
});

describe('Correction du contenu en ligne (admin, v12)', () => {
  it('corrige l’énoncé, les réponses ou l’explication d’une question du Galop', () => {
    assert.deepEqual(validerCorrection({ galopId: 'cavalier-2', id: 'g2-oreilles', enonce: '  Les oreilles pointées vers l’avant…  ' }), {
      galopId: 'cavalier-2',
      id: 'g2-oreilles',
      champs: { enonce: 'Les oreilles pointées vers l’avant…' },
    });
    assert.ok(validerCorrection({ galopId: 'cavalier-2', id: 'g3-coude', enonce: 'Un énoncé correct' }).erreur);
    assert.ok(validerCorrection({ galopId: 'cavalier-2', id: 'g2-oreilles' }).erreur);
    assert.ok(validerCorrection({ galopId: 'cavalier-2', id: 'g2-oreilles', choix: ['A', 'a'] }).erreur);
  });

  it('ajoute une question en brouillon, bonne réponse en premier', () => {
    const v = validerNouvelleQuestion(
      {
        galopId: 'cavalier-1', type: 'qcm', domaine: 'soins_cheval', difficulte: 1,
        enonce: 'Avec quoi démêle-t-on la queue ?', choix: ['Les doigts', 'L’étrille', 'Le cure-pied', 'Le bouchon'],
        explication: 'On démêle aux doigts pour ne pas casser les crins.',
      },
      () => 0,
    );
    assert.match(v.id, /^g1-admin-[a-z0-9]+$/);
    assert.equal(v.question.statut, 'brouillon');
    assert.equal(v.question.nouvelle, true);
    assert.deepEqual(v.question.bonne_reponse, [0]);
    const vf = validerNouvelleQuestion({
      galopId: 'cavalier-1', type: 'vrai_faux', domaine: 'soins_cheval', enonce: 'On monte par la gauche.', vrai: true,
      explication: 'Vrai, par tradition et pour la sécurité.',
    });
    assert.deepEqual(vf.question.bonne_reponse, [0]);
    assert.ok(validerNouvelleQuestion({ galopId: 'cavalier-1', type: 'ordre' }).erreur);
    assert.ok(validerNouvelleQuestion({ galopId: 'cavalier-1', type: 'qcm', domaine: 'x' }).erreur);
  });
});

describe('Synchronisation de l’offre sans webhook (v12.4)', () => {
  const stripeAvec = (abonnements) => ({
    subscriptions: {
      list: async ({ customer }) => ({ data: abonnements.filter((a) => a.customer === customer) }),
    },
  });

  async function synchroniser(stripe, profils, utilisateur = kenny) {
    const res = reponse();
    await creerSynchronisation({ stripe, auth: fauxAuth(utilisateur), profils, env })(requete({ jeton: 'jeton-valide' }), res);
    return res;
  }

  it('Premium annuel payé mais webhook manqué : le profil passe en Premium', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit', stripeCustomerId: 'cus_1' } });
    const res = await synchroniser(stripeAvec([abonnement({ prix: 'price_pa' })]), profils);
    assert.equal(res.statusCode, 200);
    assert.equal(res.corps.plan, 'premium');
    assert.equal(profils.docs.u1.plan, 'premium');
    assert.equal(profils.docs.u1.stripeSubscriptionId, 'sub_1');
  });

  it('aucun abonnement actif : le profil ne change pas', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit', stripeCustomerId: 'cus_1' } });
    const res = await synchroniser(stripeAvec([abonnement({ statut: 'canceled' })]), profils);
    assert.equal(res.corps.aucun, true);
    assert.equal(profils.docs.u1.plan, 'gratuit');
  });

  it('prix inconnu des variables : erreur claire, sauf si le prix porte la métadonnée « niveau »', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit', stripeCustomerId: 'cus_1' } });
    const res = await synchroniser(stripeAvec([abonnement({ prix: 'price_autre' })]), profils);
    assert.equal(res.statusCode, 409);
    assert.equal(res.corps.erreur, 'prix_inconnu');
    assert.equal(profils.docs.u1.plan, 'gratuit');

    const avecMeta = abonnement({ prix: 'price_autre' });
    avecMeta.items.data[0].price.metadata = { niveau: 'premium' };
    const res2 = await synchroniser(stripeAvec([avecMeta]), profils);
    assert.equal(res2.statusCode, 200);
    assert.equal(profils.docs.u1.plan, 'premium');
  });

  it('sans connexion : refusé ; sans client Stripe : rien à faire', async () => {
    const profils = fauxProfils({ u1: { plan: 'gratuit' } });
    const res = reponse();
    await creerSynchronisation({ stripe: stripeAvec([]), auth: fauxAuth(kenny), profils, env })(requete({}), res);
    assert.equal(res.statusCode, 401);
    const res2 = await synchroniser(stripeAvec([]), profils);
    assert.equal(res2.corps.aucun, true);
  });
});
