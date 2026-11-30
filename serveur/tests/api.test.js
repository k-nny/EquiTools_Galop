import assert from 'node:assert/strict';
import { Readable } from 'node:stream';
import { describe, it } from 'node:test';

import Stripe from 'stripe';

import { planDepuisAbonnement } from '../abonnement.js';
import { creerCheckout, creerPortail, creerSuppressionCompte, creerWebhook } from '../handlers.js';
import { niveauDepuisPrix, prixPour } from '../offres.js';

const env = {
  STRIPE_PRICE_MEDIUM_MENSUEL: 'price_mm',
  STRIPE_PRICE_MEDIUM_ANNUEL: 'price_ma',
  STRIPE_PRICE_PREMIUM_MENSUEL: 'price_pm',
  STRIPE_PRICE_PREMIUM_ANNUEL: 'price_pa',
  STRIPE_WEBHOOK_SECRET: 'whsec_test',
  APP_URL: 'https://galop.example',
};

// ---------------------------------------------------------------------------
// Faux Stripe, faux Supabase, fausses requêtes
// ---------------------------------------------------------------------------

function fauxSupabase({ utilisateur = null, profils = {} } = {}) {
  const appels = [];
  const table = {
    profils,
    appels,
    auth: {
      getUser: async (jeton) =>
        jeton === 'jeton-valide' && utilisateur
          ? { data: { user: utilisateur }, error: null }
          : { data: { user: null }, error: { message: 'invalide' } },
      admin: {
        deleteUser: async (id) => {
          appels.push({ op: 'deleteUser', id });
          return { error: null };
        },
      },
    },
    from(nom) {
      assert.equal(nom, 'profils');
      const filtres = [];
      let operation = { op: 'select' };
      const requete = {
        select: () => requete,
        update(champs) {
          operation = { op: 'update', champs };
          return requete;
        },
        delete() {
          operation = { op: 'delete' };
          return requete;
        },
        eq(colonne, valeur) {
          filtres.push([colonne, valeur]);
          return requete;
        },
        async maybeSingle() {
          const ligne = Object.values(profils).find((p) => filtres.every(([c, v]) => p[c] === v));
          return { data: ligne ? { ...ligne } : null, error: null };
        },
        then(resoudre, rejeter) {
          // update / delete attendus directement.
          const lignes = Object.values(profils).filter((p) => filtres.every(([c, v]) => p[c] === v));
          if (operation.op === 'update') for (const l of lignes) Object.assign(l, operation.champs);
          if (operation.op === 'delete') for (const l of lignes) delete profils[l.id];
          appels.push({ ...operation, filtres: [...filtres], touchees: lignes.length });
          return Promise.resolve({ error: null }).then(resoudre, rejeter);
        },
      };
      return requete;
    },
  };
  return table;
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
  const res = {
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
  return res;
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
    assert.equal(planDepuisAbonnement(abonnement({ statut: 'canceled' }), env).plan, 'gratuit');
    assert.equal(planDepuisAbonnement(abonnement({ statut: 'incomplete' }), env).plan, 'gratuit');
    assert.equal(planDepuisAbonnement(abonnement({ statut: 'unpaid' }), env).plan, 'gratuit');
  });

  it('prix inconnu → gratuit, jamais un niveau payant par défaut', () => {
    assert.equal(planDepuisAbonnement(abonnement({ prix: 'price_pirate' }), env).plan, 'gratuit');
  });
});

describe('/api/checkout', () => {
  it('refuse sans connexion', async () => {
    const handler = creerCheckout({ stripe: fauxStripe(), supabase: fauxSupabase(), env });
    const res = reponse();
    await handler(requete({ corps: { niveau: 'premium', periode: 'mensuel' } }), res);
    assert.equal(res.statusCode, 401);
  });

  it('refuse une méthode autre que POST', async () => {
    const handler = creerCheckout({ stripe: fauxStripe(), supabase: fauxSupabase(), env });
    const res = reponse();
    await handler(requete({ methode: 'GET' }), res);
    assert.equal(res.statusCode, 405);
  });

  it('refuse une offre inconnue', async () => {
    const supabase = fauxSupabase({ utilisateur: kenny, profils: { u1: { id: 'u1', plan: 'gratuit' } } });
    const handler = creerCheckout({ stripe: fauxStripe(), supabase, env });
    const res = reponse();
    await handler(requete({ jeton: 'jeton-valide', corps: { niveau: 'premium', periode: 'a_vie' } }), res);
    assert.equal(res.statusCode, 400);
  });

  it('crée le client Stripe puis la session de paiement', async () => {
    const supabase = fauxSupabase({ utilisateur: kenny, profils: { u1: { id: 'u1', plan: 'gratuit' } } });
    const stripe = fauxStripe();
    const res = reponse();
    await creerCheckout({ stripe, supabase, env })(
      requete({ jeton: 'jeton-valide', corps: { niveau: 'medium', periode: 'annuel' } }),
      res,
    );
    assert.equal(res.statusCode, 200);
    assert.equal(res.corps.url, 'https://checkout.stripe.test/s');
    assert.equal(supabase.profils.u1.stripe_customer_id, 'cus_nouveau');
    assert.equal(supabase.profils.u1.plan, 'gratuit', 'le plan ne change qu’au webhook');
    const session = stripe.appels.find((a) => a.op === 'checkout.create').params;
    assert.equal(session.mode, 'subscription');
    assert.deepEqual(session.line_items, [{ price: 'price_ma', quantity: 1 }]);
    assert.equal(session.client_reference_id, 'u1');
    assert.equal(session.success_url, 'https://galop.example/?paiement=ok');
  });

  it('déjà abonné : envoie vers le portail au lieu d’un 2e abonnement', async () => {
    const supabase = fauxSupabase({
      utilisateur: kenny,
      profils: { u1: { id: 'u1', plan: 'medium', stripe_customer_id: 'cus_1', stripe_subscription_id: 'sub_1' } },
    });
    const stripe = fauxStripe();
    const res = reponse();
    await creerCheckout({ stripe, supabase, env })(
      requete({ jeton: 'jeton-valide', corps: { niveau: 'premium', periode: 'mensuel' } }),
      res,
    );
    assert.equal(res.corps.portail, true);
    assert.equal(stripe.appels.some((a) => a.op === 'checkout.create'), false);
  });
});

describe('/api/webhook', () => {
  it('rejette un événement non signé ou mal signé', async () => {
    const supabase = fauxSupabase({ profils: { u1: { id: 'u1', plan: 'gratuit' } } });
    const handler = creerWebhook({ stripe: fauxStripe(), supabase, env });
    const { charge } = evenementSigne('customer.subscription.updated', abonnement());
    const res = reponse();
    await handler(requete({ corps: charge, entetes: { 'stripe-signature': 't=1,v1=faux' } }), res);
    assert.equal(res.statusCode, 400);
    assert.equal(supabase.profils.u1.plan, 'gratuit');
  });

  it('paiement terminé → le profil passe au niveau payé', async () => {
    const supabase = fauxSupabase({ profils: { u1: { id: 'u1', plan: 'gratuit' } } });
    const stripe = fauxStripe({ abonnements: { sub_1: abonnement({ prix: 'price_mm', userId: null }) } });
    const { charge, signature } = evenementSigne('checkout.session.completed', {
      object: 'checkout.session',
      mode: 'subscription',
      subscription: 'sub_1',
      client_reference_id: 'u1',
    });
    const res = reponse();
    await creerWebhook({ stripe, supabase, env })(requete({ corps: charge, entetes: { 'stripe-signature': signature } }), res);
    assert.equal(res.statusCode, 200);
    assert.equal(supabase.profils.u1.plan, 'medium');
    assert.equal(supabase.profils.u1.stripe_subscription_id, 'sub_1');
    assert.ok(supabase.profils.u1.plan_fin_le);
  });

  it('changement d’offre dans le portail → nouveau niveau', async () => {
    const supabase = fauxSupabase({
      profils: { u1: { id: 'u1', plan: 'medium', stripe_subscription_id: 'sub_1', stripe_customer_id: 'cus_1' } },
    });
    const { charge, signature } = evenementSigne('customer.subscription.updated', abonnement({ prix: 'price_pa' }));
    await creerWebhook({ stripe: fauxStripe(), supabase, env })(
      requete({ corps: charge, entetes: { 'stripe-signature': signature } }),
      reponse(),
    );
    assert.equal(supabase.profils.u1.plan, 'premium');
  });

  it('abonnement résilié → retour au gratuit', async () => {
    const supabase = fauxSupabase({
      profils: { u1: { id: 'u1', plan: 'premium', stripe_subscription_id: 'sub_1', stripe_customer_id: 'cus_1' } },
    });
    const { charge, signature } = evenementSigne('customer.subscription.deleted', abonnement({ statut: 'canceled' }));
    await creerWebhook({ stripe: fauxStripe(), supabase, env })(
      requete({ corps: charge, entetes: { 'stripe-signature': signature } }),
      reponse(),
    );
    assert.equal(supabase.profils.u1.plan, 'gratuit');
    assert.equal(supabase.profils.u1.stripe_subscription_id, null);
  });

  it('la résiliation d’un ancien abonnement n’efface pas le nouveau', async () => {
    const supabase = fauxSupabase({
      profils: { u1: { id: 'u1', plan: 'premium', stripe_subscription_id: 'sub_2', stripe_customer_id: 'cus_1' } },
    });
    const { charge, signature } = evenementSigne('customer.subscription.deleted', abonnement({ id: 'sub_1', statut: 'canceled' }));
    await creerWebhook({ stripe: fauxStripe(), supabase, env })(
      requete({ corps: charge, entetes: { 'stripe-signature': signature } }),
      reponse(),
    );
    assert.equal(supabase.profils.u1.plan, 'premium');
    assert.equal(supabase.profils.u1.stripe_subscription_id, 'sub_2');
  });

  it('ignore les autres événements', async () => {
    const supabase = fauxSupabase({ profils: { u1: { id: 'u1', plan: 'gratuit' } } });
    const { charge, signature } = evenementSigne('invoice.paid', { object: 'invoice' });
    const res = reponse();
    await creerWebhook({ stripe: fauxStripe(), supabase, env })(
      requete({ corps: charge, entetes: { 'stripe-signature': signature } }),
      res,
    );
    assert.equal(res.corps.ignore, 'invoice.paid');
    assert.equal(supabase.profils.u1.plan, 'gratuit');
  });
});

describe('/api/portail et /api/supprimer-compte', () => {
  it('portail : refusé sans abonnement', async () => {
    const supabase = fauxSupabase({ utilisateur: kenny, profils: { u1: { id: 'u1', plan: 'gratuit' } } });
    const res = reponse();
    await creerPortail({ stripe: fauxStripe(), supabase, env })(requete({ jeton: 'jeton-valide' }), res);
    assert.equal(res.statusCode, 400);
  });

  it('suppression : résilie l’abonnement puis supprime profil et compte', async () => {
    const supabase = fauxSupabase({
      utilisateur: kenny,
      profils: { u1: { id: 'u1', plan: 'premium', stripe_subscription_id: 'sub_1', stripe_customer_id: 'cus_1' } },
    });
    const stripe = fauxStripe();
    const res = reponse();
    await creerSuppressionCompte({ stripe, supabase, env })(requete({ jeton: 'jeton-valide' }), res);
    assert.equal(res.statusCode, 200);
    assert.ok(stripe.appels.some((a) => a.op === 'subscriptions.cancel' && a.id === 'sub_1'));
    assert.equal(supabase.profils.u1, undefined);
    assert.ok(supabase.appels.some((a) => a.op === 'deleteUser' && a.id === 'u1'));
  });
});
