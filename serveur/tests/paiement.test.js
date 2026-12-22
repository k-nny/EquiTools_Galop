// Cycle de vie complet d'un abonnement, avec un faux Stripe qui garde un état
// (clients, abonnements, factures) et la vraie vérification de signature.

import assert from 'node:assert/strict';
import { Readable } from 'node:stream';
import { beforeEach, describe, it } from 'node:test';

import Stripe from 'stripe';

import { EVENEMENTS_SUIVIS, offreDepassee, relireOffre } from '../abonnement.js';
import { diagnostiquerPaiement } from '../diagnostic.js';
import { creerCheckout, creerDebutQuiz, creerPortail, creerSuppressionCompte, creerSynchronisation, creerWebhook } from '../handlers.js';
import { urlApp } from '../http.js';

const env = {
  STRIPE_SECRET_KEY: 'sk_test_faux',
  STRIPE_PRICE_MEDIUM_MENSUEL: 'price_mm',
  STRIPE_PRICE_MEDIUM_ANNUEL: 'price_ma',
  STRIPE_PRICE_PREMIUM_MENSUEL: 'price_pm',
  STRIPE_PRICE_PREMIUM_ANNUEL: 'price_pa',
  STRIPE_WEBHOOK_SECRET: 'whsec_test',
  APP_URL: 'https://galop.example',
};

const JOUR = 86_400;
const DEBUT = 1_798_000_000; // secondes
const iso = (s) => new Date(s * 1000).toISOString();
const absent = () => Object.assign(new Error('No such customer'), { code: 'resource_missing' });

class CompteStripe {
  constructor() {
    this.clients = new Set(['cus_1']);
    this.abonnements = new Map();
    this.factures = [];
    this.sessions = [];
    this.appels = [];
    this.webhooks = new Stripe('sk_test_faux').webhooks;
    this.panne = false;
    this.supprimes = new Set();
    const compte = this;
    this.subscriptions = {
      async list({ customer }) {
        if (compte.panne) throw new Error('Stripe indisponible');
        if (!compte.clients.has(customer)) throw absent();
        return structuredClone({ data: [...compte.abonnements.values()].filter((a) => a.customer === customer && a.status !== 'canceled') });
      },
      async cancel(id) {
        compte.appels.push(['cancel', id]);
        compte.abonnements.get(id).status = 'canceled';
      },
    };
    this.customers = {
      async create(params, options) {
        compte.appels.push(['client', params, options]);
        compte.clients.add('cus_neuf');
        return { id: 'cus_neuf' };
      },
    };
    this.checkout = {
      sessions: {
        async create(params) {
          if (compte.supprimes.has(params.customer)) throw Object.assign(absent(), { param: 'customer' });
          compte.appels.push(['checkout', params]);
          return { url: 'https://checkout.test' };
        },
        list: async () => ({ data: compte.sessions }),
        expire: async (id) => compte.appels.push(['expire', id]),
      },
    };
    this.billingPortal = {
      sessions: {
        async create(params) {
          compte.appels.push(['portail', params]);
          return { url: 'https://portail.test' };
        },
      },
    };
    this.invoices = { list: async ({ customer }) => ({ data: compte.factures.filter((f) => f.customer === customer) }) };
  }

  abonner(champs = {}) {
    const { prix = 'price_pa', fin = DEBUT + 365 * JOUR, ...reste } = champs;
    const a = {
      id: 'sub_1',
      object: 'subscription',
      status: 'active',
      customer: 'cus_1',
      cancel_at: null,
      cancel_at_period_end: false,
      metadata: { user_id: 'u1', app: 'equitools-galop' },
      items: { data: [{ price: { id: prix }, current_period_end: fin }] },
      ...reste,
    };
    this.abonnements.set(a.id, a);
    return a;
  }

  fait(op) {
    return this.appels.filter(([o]) => o === op);
  }
}

function fauxProfils(docs) {
  return {
    docs,
    lire: async (uid) => (docs[uid] ? { id: uid, ...docs[uid] } : null),
    maj: async (uid, champs) => {
      docs[uid] = { ...(docs[uid] ?? {}), ...champs };
    },
    ecrireOffre: async (uid, champs) => {
      if (!docs[uid] || (docs[uid].stripeLuLe ?? 0) > champs.stripeLuLe) return false;
      docs[uid] = { ...docs[uid], ...champs };
      return true;
    },
    trouverParClient: async (id) => {
      const e = Object.entries(docs).find(([, d]) => d.stripeCustomerId === id);
      return e ? { id: e[0], ...e[1] } : null;
    },
    supprimer: async (uid) => {
      delete docs[uid];
    },
    decompterQuiz: async (uid, calcul) => {
      const r = calcul(docs[uid]);
      if (r.autorise) docs[uid].quotas = r.quotas;
      return r;
    },
  };
}

function requete({ corps, jeton, entetes = {} } = {}) {
  const req = Readable.from([Buffer.from(corps === undefined ? '' : typeof corps === 'string' ? corps : JSON.stringify(corps))]);
  req.method = 'POST';
  req.headers = { ...(jeton ? { authorization: `Bearer ${jeton}` } : {}), ...entetes };
  return req;
}

const reponse = () => ({ setHeader() {}, end(t) { this.corps = JSON.parse(t); } });

const auth = {
  supprimes: [],
  verifierJeton: async (j) => (j === 'ok' ? { id: 'u1', email: 'eleve@example.com' } : null),
  supprimerUtilisateur: async (uid) => auth.supprimes.push(uid),
};

let stripe;
let profils;
let traces;
let horloge;
const suivi = { noterWebhook: async (c) => Object.assign(traces, c), lireWebhook: async () => traces };

beforeEach(() => {
  stripe = new CompteStripe();
  profils = fauxProfils({ u1: { plan: 'gratuit', stripeCustomerId: 'cus_1' } });
  traces = {};
  horloge = 1000;
});

const deps = () => ({ stripe, profils, auth, suivi, env });

async function appeler(creer, corps, entetes) {
  const res = reponse();
  await creer(deps())(requete({ jeton: 'ok', corps, entetes }), res);
  return res;
}

async function webhook(type, objet, { secret = env.STRIPE_WEBHOOK_SECRET, environnement = env, le } = {}) {
  const charge = JSON.stringify({ id: 'evt_1', object: 'event', type, data: { object: objet } });
  const signature = Stripe.webhooks.generateTestHeaderString({ payload: charge, secret });
  const res = reponse();
  await creerWebhook({ ...deps(), env: environnement, maintenant: () => le ?? (horloge += 1000) })(
    requete({ corps: charge, entetes: { 'stripe-signature': signature } }),
    res,
  );
  return res;
}

const profil = () => profils.docs.u1;

describe('Cycle de vie d’un abonnement', () => {
  it('achat → offre active, avec sa date de renouvellement', async () => {
    const a = stripe.abonner();
    const res = await webhook('checkout.session.completed', { object: 'checkout.session', customer: 'cus_1', client_reference_id: 'u1' });
    assert.equal(res.statusCode, 200);
    assert.equal(profil().plan, 'premium');
    assert.equal(profil().stripeSubscriptionId, a.id);
    assert.equal(profil().planFinLe, iso(DEBUT + 365 * JOUR));
    assert.equal(profil().planResilie, false);
    assert.equal(profil().planImpaye, false);
  });

  it('renouvellement → nouvelle date', async () => {
    const a = stripe.abonner();
    await webhook('customer.subscription.created', a);
    a.items.data[0].current_period_end += 365 * JOUR;
    await webhook('invoice.paid', { object: 'invoice', customer: 'cus_1' });
    assert.equal(profil().plan, 'premium');
    assert.equal(profil().planFinLe, iso(DEBUT + 730 * JOUR));
  });

  it('changement d’offre dans le portail → nouveau niveau', async () => {
    const a = stripe.abonner();
    await webhook('customer.subscription.created', a);
    a.items.data[0].price.id = 'price_mm';
    await webhook('customer.subscription.updated', a);
    assert.equal(profil().plan, 'medium');
  });

  it('paiement refusé → avantages retirés tout de suite, sans toucher au reste', async () => {
    Object.assign(profil(), { pseudo: 'Kenny', quotas: { '2026-12': { 'cavalier-1': 4 } } });
    const a = stripe.abonner();
    await webhook('customer.subscription.created', a);
    a.status = 'past_due';
    await webhook('invoice.payment_failed', { object: 'invoice', customer: 'cus_1' });
    assert.equal(profil().plan, 'gratuit');
    assert.equal(profil().planImpaye, true);
    assert.equal(profil().stripeSubscriptionId, 'sub_1', 'le lien reste : on régularise le même abonnement');
    assert.equal(profil().pseudo, 'Kenny');
    assert.deepEqual(profil().quotas, { '2026-12': { 'cavalier-1': 4 } });
  });

  it('paiement régularisé → l’offre revient seule', async () => {
    const a = stripe.abonner({ status: 'past_due' });
    await webhook('customer.subscription.updated', a);
    assert.equal(profil().planImpaye, true);
    a.status = 'active';
    await webhook('invoice.paid', { object: 'invoice', customer: 'cus_1' });
    assert.equal(profil().plan, 'premium');
    assert.equal(profil().planImpaye, false);
  });

  it('résiliation en fin de période : l’offre reste, puis s’arrête', async () => {
    for (const champs of [{ cancel_at_period_end: true }, { cancel_at: DEBUT + 365 * JOUR }]) {
      const a = stripe.abonner(champs);
      await webhook('customer.subscription.updated', a);
      assert.equal(profil().plan, 'premium');
      assert.equal(profil().planResilie, true);
      assert.equal(profil().planFinLe, iso(DEBUT + 365 * JOUR));
      a.status = 'canceled';
      await webhook('customer.subscription.deleted', a);
      assert.equal(profil().plan, 'gratuit');
      assert.equal(profil().planResilie, false);
      assert.equal(profil().stripeSubscriptionId, null);
    }
  });

  it('la fin d’un ancien abonnement n’efface pas le nouveau', async () => {
    const ancien = stripe.abonner({ id: 'sub_0', status: 'canceled' });
    stripe.abonner({ id: 'sub_2', prix: 'price_mm' });
    await webhook('customer.subscription.deleted', ancien);
    assert.equal(profil().plan, 'medium');
    assert.equal(profil().stripeSubscriptionId, 'sub_2');
  });
});

describe('Événements en double, en désordre ou étrangers', () => {
  it('le même événement reçu trois fois donne le même profil', async () => {
    const a = stripe.abonner();
    await webhook('customer.subscription.created', a);
    const { stripeLuLe: _, ...premier } = profil();
    await webhook('customer.subscription.created', a);
    await webhook('customer.subscription.created', a);
    const { stripeLuLe: __, ...dernier } = profil();
    assert.deepEqual(dernier, premier);
  });

  it('un vieil événement « actif » arrivé après l’impayé ne redonne pas l’offre', async () => {
    const a = stripe.abonner();
    const vieux = structuredClone(a);
    a.status = 'past_due';
    await webhook('customer.subscription.updated', a);
    await webhook('customer.subscription.created', vieux);
    assert.equal(profil().plan, 'gratuit');
    assert.equal(profil().planImpaye, true);
  });

  it('une lecture plus ancienne n’écrase pas une plus récente', async () => {
    const a = stripe.abonner();
    await webhook('customer.subscription.created', a, { le: 5000 });
    a.status = 'past_due';
    const res = await webhook('customer.subscription.updated', a, { le: 4000 });
    assert.equal(res.corps.ignore, 'lecture_depassee');
    assert.equal(profil().plan, 'premium');
  });

  it('événement d’une autre appli EquiTools : ignoré, aucun profil créé', async () => {
    stripe.clients.add('cus_dressage');
    const autre = stripe.abonner({ id: 'sub_d', customer: 'cus_dressage', metadata: { user_id: 'u9', app: 'equitools-dressage' } });
    assert.equal((await webhook('customer.subscription.created', autre)).corps.ignore, 'autre_application');
    autre.metadata = { user_id: 'u9' };
    assert.equal((await webhook('customer.subscription.created', autre)).corps.ignore, 'profil_inconnu');
    assert.deepEqual(Object.keys(profils.docs), ['u1']);
    assert.equal(traces.dernierApplique, undefined);
    assert.equal(traces.dernier.type, 'customer.subscription.created');
  });

  it('client créé à la main dans Stripe (simulation) : retrouvé par user_id', async () => {
    stripe.clients.add('cus_horloge');
    const a = stripe.abonner({ customer: 'cus_horloge' });
    await webhook('customer.subscription.created', a);
    assert.equal(profil().plan, 'premium');
    assert.equal(profil().stripeCustomerId, 'cus_horloge');
  });

  it('événement après la suppression du compte : ne recrée pas le profil', async () => {
    const a = stripe.abonner();
    delete profils.docs.u1;
    await webhook('customer.subscription.updated', a);
    assert.deepEqual(profils.docs, {});
    assert.equal(await relireOffre({ id: 'u1', stripeCustomerId: 'cus_1' }, deps()).then((r) => r.ignore), 'lecture_depassee');
  });

  it('prix inconnu : le profil ne change pas', async () => {
    Object.assign(profil(), { plan: 'medium' });
    const a = stripe.abonner({ prix: 'price_autre' });
    assert.equal((await webhook('customer.subscription.updated', a)).corps.prixInconnu, 'price_autre');
    assert.equal(profil().plan, 'medium');
  });

  it('Stripe indisponible : erreur, pour que Stripe renvoie l’événement', async () => {
    stripe.panne = true;
    await assert.rejects(webhook('invoice.paid', { object: 'invoice', customer: 'cus_1' }), /indisponible/);
  });

  it('mauvais secret → 400 ; secret absent → 500', async () => {
    const a = stripe.abonner();
    assert.equal((await webhook('customer.subscription.created', a, { secret: 'whsec_autre' })).statusCode, 400);
    const res = await webhook('customer.subscription.created', a, { environnement: { ...env, STRIPE_WEBHOOK_SECRET: '' } });
    assert.equal(res.statusCode, 500);
    assert.equal(res.corps.erreur, 'webhook_non_configure');
    assert.equal(profil().plan, 'gratuit');
  });

  it('secret collé avec une espace ou un retour à la ligne : accepté', async () => {
    const res = await webhook('customer.subscription.created', stripe.abonner(), {
      environnement: { ...env, STRIPE_WEBHOOK_SECRET: ' whsec_test\n' },
    });
    assert.equal(res.statusCode, 200);
  });
});

describe('Jamais deux abonnements', () => {
  const acheter = () => appeler(creerCheckout, { niveau: 'premium', periode: 'annuel' });

  it('webhook manqué : l’achat suivant ouvre le portail et répare le profil', async () => {
    stripe.abonner();
    const res = await acheter();
    assert.equal(res.corps.portail, true);
    assert.equal(profil().plan, 'premium');
    assert.equal(stripe.fait('checkout').length, 0);
  });

  it('impayé : portail, pas un second abonnement', async () => {
    stripe.abonner({ status: 'past_due' });
    assert.equal((await acheter()).corps.portail, true);
    assert.equal(profil().planImpaye, true);
    assert.equal(stripe.fait('checkout').length, 0);
  });

  it('abonnement terminé mais encore noté dans le profil : l’achat est possible', async () => {
    Object.assign(profil(), { stripeSubscriptionId: 'sub_1' });
    stripe.abonner({ status: 'canceled' });
    assert.equal((await acheter()).corps.portail, false);
  });

  it('les pages de paiement restées ouvertes sont fermées', async () => {
    stripe.sessions = [{ id: 'cs_vieux' }];
    await acheter();
    assert.deepEqual(stripe.fait('expire'), [['expire', 'cs_vieux']]);
  });

  it('client Stripe disparu (autre compte, passage en réel) : un nouveau est créé', async () => {
    stripe.clients.clear();
    assert.equal((await acheter()).statusCode, 200);
    assert.equal(profil().stripeCustomerId, 'cus_neuf');
    assert.match(stripe.fait('client')[0][2].idempotencyKey, /^galop-client-u1-cus_1$/);
  });
});

describe('Client supprimé dans Stripe', () => {
  it('l’achat repart avec un nouveau client', async () => {
    stripe.supprimes.add('cus_1');
    const res = await appeler(creerCheckout, { niveau: 'medium', periode: 'mensuel' });
    assert.equal(res.statusCode, 200);
    assert.equal(profil().stripeCustomerId, 'cus_neuf');
    assert.equal(stripe.fait('checkout')[0][1].customer, 'cus_neuf');
  });
});

describe('Portail et régularisation', () => {
  it('retour vers l’app, configuration propre à Galop si elle est donnée', async () => {
    await appeler((d) => creerPortail({ ...d, env: { ...env, STRIPE_PORTAIL_CONFIG: 'bpc_1' } }));
    const [, params] = stripe.fait('portail')[0];
    assert.equal(params.return_url, 'https://galop.example/?abonnement=retour');
    assert.equal(params.configuration, 'bpc_1');
  });

  it('« Régler » ouvre la facture refusée, sinon le portail', async () => {
    assert.equal((await appeler(creerPortail, { regler: true })).corps.url, 'https://portail.test');
    stripe.factures = [{ customer: 'cus_1', hosted_invoice_url: 'https://facture.test' }];
    assert.equal((await appeler(creerPortail, { regler: true })).corps.url, 'https://facture.test');
    assert.equal((await appeler(creerPortail)).corps.url, 'https://portail.test');
  });
});

describe('Relecture à la demande', () => {
  it('fin d’abonnement sans webhook : l’offre est retirée', async () => {
    Object.assign(profil(), { plan: 'premium', stripeSubscriptionId: 'sub_1' });
    stripe.abonner({ status: 'canceled' });
    const res = await appeler(creerSynchronisation);
    assert.equal(res.corps.plan, 'gratuit');
    assert.equal(profil().plan, 'gratuit');
  });

  it('impayé : signalé à l’app', async () => {
    stripe.abonner({ status: 'past_due' });
    assert.deepEqual((({ plan, impaye }) => ({ plan, impaye }))((await appeler(creerSynchronisation)).corps), { plan: 'gratuit', impaye: true });
  });

  it('client inconnu de ce compte Stripe : l’offre n’est pas retirée', async () => {
    Object.assign(profil(), { plan: 'premium' });
    stripe.clients.clear();
    const res = await appeler(creerSynchronisation);
    assert.equal(res.corps.plan, 'premium');
    assert.equal(profil().plan, 'premium');
  });

  it('Premium à vie : rien à relire', async () => {
    Object.assign(profil(), { vie: true });
    stripe.panne = true;
    assert.equal((await appeler(creerSynchronisation)).corps.plan, 'premium');
  });

  const demarrer = () =>
    appeler((d) => creerDebutQuiz({ ...d, maintenant: () => new Date((DEBUT + JOUR) * 1000) }), {
      galopId: 'cavalier-1',
      periode: 47,
      questions: ['a', 'b'],
    });

  it('quiz commencé après la période payée : Stripe est relu avant le quota', async () => {
    const mois = new Date((DEBUT + JOUR) * 1000).toISOString().slice(0, 7);
    Object.assign(profil(), { plan: 'premium', planFinLe: iso(DEBUT), quotas: { [mois]: { 'cavalier-1': 1 } } });
    stripe.abonner({ status: 'canceled' });
    assert.equal((await demarrer()).statusCode, 403);
    assert.equal(profil().plan, 'gratuit');

    // Renouvelé : la relecture garde l'offre.
    Object.assign(profil(), { plan: 'premium', planFinLe: iso(DEBUT) });
    stripe.abonner();
    assert.equal((await demarrer()).statusCode, 200);
  });

  it('Stripe en panne à ce moment-là : l’élève garde son offre', async () => {
    Object.assign(profil(), { plan: 'premium', planFinLe: iso(DEBUT) });
    stripe.panne = true;
    assert.equal((await demarrer()).statusCode, 200);
  });

  it('offreDepassee : seulement une offre payée dont la date est passée', () => {
    const base = { plan: 'premium', stripeCustomerId: 'cus_1', planFinLe: iso(DEBUT) };
    const apres = (DEBUT + 1) * 1000;
    assert.equal(offreDepassee(base, apres), true);
    assert.equal(offreDepassee(base, (DEBUT - 1) * 1000), false);
    assert.equal(offreDepassee({ ...base, vie: true }, apres), false);
    assert.equal(offreDepassee({ ...base, plan: 'gratuit' }, apres), false);
    assert.equal(offreDepassee({ ...base, stripeCustomerId: undefined }, apres), false);
    assert.equal(offreDepassee(null, apres), false);
  });
});

describe('Suppression du compte', () => {
  it('résilie aussi un abonnement impayé, même absent du profil', async () => {
    stripe.abonner({ status: 'past_due' });
    assert.equal((await appeler(creerSuppressionCompte)).statusCode, 200);
    assert.deepEqual(stripe.fait('cancel'), [['cancel', 'sub_1']]);
    assert.deepEqual(profils.docs, {});
  });

  it('abonnement déjà terminé : la suppression passe', async () => {
    Object.assign(profil(), { stripeSubscriptionId: 'sub_1' });
    stripe.abonner({ status: 'canceled' });
    assert.equal((await appeler(creerSuppressionCompte)).statusCode, 200);
  });

  it('Stripe en panne : rien n’est effacé', async () => {
    stripe.panne = true;
    await assert.rejects(appeler(creerSuppressionCompte));
    assert.ok(profils.docs.u1);
  });
});

describe('Adresse de retour', () => {
  const req = (hote) => ({ headers: { 'x-forwarded-host': hote } });
  it('en production : APP_URL', () => {
    assert.equal(urlApp({ VERCEL_ENV: 'production', APP_URL: 'https://galop.fr/' }, req('x.vercel.app')), 'https://galop.fr');
  });
  it('sur un aperçu : le même domaine que la demande, pour garder la session', () => {
    const e = { VERCEL_ENV: 'preview', APP_URL: 'https://galop.fr', VERCEL_BRANCH_URL: 'galop-git-dev.vercel.app' };
    assert.equal(urlApp(e, req('galop-abc.vercel.app')), 'https://galop-abc.vercel.app');
    assert.equal(urlApp(e, req('pirate.example')), 'https://galop-git-dev.vercel.app');
    assert.equal(urlApp(e, undefined), 'https://galop-git-dev.vercel.app');
  });
});

describe('Diagnostic du paiement', () => {
  const PRIX = {
    price_mm: ['month', 199],
    price_ma: ['year', 1990],
    price_pm: ['month', 399],
    price_pa: ['year', 3990],
  };

  function preparer() {
    stripe.prices = {
      retrieve: async (id) => {
        if (!PRIX[id]) throw absent();
        const [interval, unit_amount] = PRIX[id];
        return { id, active: true, currency: 'eur', unit_amount, recurring: { interval, interval_count: 1 } };
      },
    };
    stripe.points = [
      { url: 'https://dressage.example/api/webhook', status: 'enabled', enabled_events: ['*'] },
      { url: 'https://galop.example/api/webhook?x-vercel-protection-bypass=TRES_SECRET', status: 'enabled', enabled_events: [...EVENEMENTS_SUIVIS] },
    ];
    stripe.webhookEndpoints = { list: async () => ({ data: stripe.points }) };
    stripe.billingPortal.configurations = {
      list: async () => ({ data: [{ active: true, features: { subscription_cancel: { enabled: true }, subscription_update: { enabled: true } } }] }),
    };
  }

  const point = (d, titre) => d.points.find((p) => p.titre === titre);
  const lancer = (e = env) => diagnostiquerPaiement({ stripe, env: e, suivi, req: { headers: {} } });

  it('tout est bon', async () => {
    preparer();
    traces = { dernier: { type: 'invoice.paid', le: 1 } };
    const d = await lancer();
    assert.deepEqual(d.points.filter((p) => p.etat !== 'ok'), []);
    assert.equal(d.mode, 'test');
  });

  it('ne renvoie jamais un secret', async () => {
    preparer();
    const texte = JSON.stringify(await lancer());
    for (const s of ['TRES_SECRET', 'whsec_test', 'sk_test_faux']) assert.equal(texte.includes(s), false, s);
  });

  it('repère chaque erreur de configuration', async () => {
    preparer();
    stripe.points[1].enabled_events = ['checkout.session.completed'];
    const d = await lancer({ ...env, STRIPE_PRICE_PREMIUM_ANNUEL: 'price_absent', STRIPE_PRICE_MEDIUM_ANNUEL: 'price_mm', STRIPE_PRICE_PREMIUM_MENSUEL: '', STRIPE_WEBHOOK_SECRET: 'sk_test_x' });
    assert.match(point(d, 'Prix premium annuel').detail, /n’existe pas/);
    assert.match(point(d, 'Prix medium annuel').detail, /pas un abonnement annuel/);
    assert.match(point(d, 'Prix premium mensuel').detail, /STRIPE_PRICE_PREMIUM_MENSUEL est vide/);
    assert.match(point(d, 'Webhook déclaré dans Stripe').detail, /invoice\.payment_failed/);
    assert.equal(point(d, 'Secret du webhook').etat, 'erreur');
    assert.equal(point(d, 'Dernier événement reçu').etat, 'erreur');
    stripe.points.pop();
    assert.match(point(await lancer(), 'Webhook déclaré dans Stripe').detail, /Aucun webhook vers https:\/\/galop\.example.*dressage\.example/);
  });
});
