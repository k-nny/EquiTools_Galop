import assert from 'node:assert/strict';
import { Readable } from 'node:stream';
import { describe, it } from 'node:test';

import Stripe from 'stripe';

import { planDepuisAbonnement } from '../abonnement.js';
import { creerCheckout, creerDebutQuiz, creerPortail, creerSuppressionCompte, creerWebhook } from '../handlers.js';
import { niveauDepuisPrix, prixPour } from '../offres.js';
import { decompter, moisDe } from '../quota.js';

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
