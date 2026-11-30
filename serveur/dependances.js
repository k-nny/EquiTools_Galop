// Clients réels Stripe et Supabase, créés à partir des variables Vercel.

import { createClient } from '@supabase/supabase-js';
import Stripe from 'stripe';

import { repondre } from './http.js';

const REQUISES = ['STRIPE_SECRET_KEY', 'SUPABASE_URL', 'SUPABASE_SERVICE_ROLE_KEY'];

let cache;

export function dependances() {
  if (cache) return cache;
  const env = process.env;
  const manquantes = REQUISES.filter((nom) => !env[nom]);
  if (manquantes.length > 0) {
    throw new Error(`Variables d'environnement manquantes : ${manquantes.join(', ')}`);
  }
  cache = {
    env,
    stripe: new Stripe(env.STRIPE_SECRET_KEY),
    supabase: createClient(env.SUPABASE_URL, env.SUPABASE_SERVICE_ROLE_KEY, {
      auth: { persistSession: false, autoRefreshToken: false },
    }),
  };
  return cache;
}

/** Enveloppe une fabrique de handler : erreurs journalisées, réponse 500 sobre. */
export function fonction(fabrique) {
  return async (req, res) => {
    try {
      return await fabrique(dependances())(req, res);
    } catch (erreur) {
      console.error(erreur);
      return repondre(res, 500, { erreur: 'serveur' });
    }
  };
}
