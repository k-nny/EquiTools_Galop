// Clients réels Stripe et Firebase Admin, créés à partir des variables Vercel.

import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import Stripe from 'stripe';

import { normaliserClePrivee } from './cle_privee.js';
import { repondre } from './http.js';

/** Collection Firestore des profils, dans le projet Firebase propre à EquiTools Galop. */
export const COLLECTION_PROFILS = 'profils';

const REQUISES = [
  'STRIPE_SECRET_KEY',
  'FIREBASE_PROJECT_ID',
  'FIREBASE_CLIENT_EMAIL',
  'FIREBASE_PRIVATE_KEY',
];

let cache;

function firebase(env) {
  const app =
    getApps()[0] ??
    initializeApp({
      credential: cert({
        projectId: env.FIREBASE_PROJECT_ID,
        clientEmail: env.FIREBASE_CLIENT_EMAIL,
        // Guillemets, « \n », retours à la ligne, JSON entier : tout est accepté.
        privateKey: normaliserClePrivee(env.FIREBASE_PRIVATE_KEY),
      }),
    });
  const collection = getFirestore(app).collection(COLLECTION_PROFILS);
  const authAdmin = getAuth(app);

  const auth = {
    async supprimerUtilisateur(uid) {
      await authAdmin.deleteUser(uid);
    },
    async verifierJeton(jeton) {
      try {
        const decode = await authAdmin.verifyIdToken(jeton);
        return { id: decode.uid, email: decode.email ?? null };
      } catch {
        return null;
      }
    },
  };

  const profils = {
    async lire(uid) {
      const doc = await collection.doc(uid).get();
      return doc.exists ? { id: doc.id, ...doc.data() } : null;
    },
    async maj(uid, champs) {
      await collection.doc(uid).set(champs, { merge: true });
    },
    async trouverParClient(clientId) {
      const resultat = await collection.where('stripeCustomerId', '==', clientId).limit(1).get();
      return resultat.empty ? null : { id: resultat.docs[0].id, ...resultat.docs[0].data() };
    },
    async supprimer(uid) {
      await collection.doc(uid).delete();
    },
    // Transaction : deux quiz commencés en même temps ne peuvent pas passer
    // tous les deux sous la limite.
    async decompterQuiz(uid, calcul) {
      const ref = collection.doc(uid);
      return collection.firestore.runTransaction(async (transaction) => {
        const doc = await transaction.get(ref);
        if (!doc.exists) return null;
        const resultat = calcul(doc.data());
        if (resultat.autorise) transaction.update(ref, { quotas: resultat.quotas });
        return resultat;
      });
    },
  };

  return { auth, profils };
}

export function dependances() {
  if (cache) return cache;
  const env = process.env;
  const manquantes = REQUISES.filter((nom) => !env[nom]);
  if (manquantes.length > 0) {
    throw new Error(`Variables d'environnement manquantes : ${manquantes.join(', ')}`);
  }
  cache = { env, stripe: new Stripe(env.STRIPE_SECRET_KEY), ...firebase(env) };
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
