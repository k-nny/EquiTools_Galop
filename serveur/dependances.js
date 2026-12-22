// Clients réels Stripe et Firebase Admin, créés à partir des variables Vercel.

import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import Stripe from 'stripe';

import { normaliserClePrivee } from './cle_privee.js';
import { repondre } from './http.js';

/** Collection Firestore des profils, dans le projet Firebase propre à EquiTools Galop. */
export const COLLECTION_PROFILS = 'profils';

/** Sous-collection des quiz en cours : profils/{uid}/enCours/{galopId}. */
export const COLLECTION_EN_COURS = 'enCours';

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
    async trouverParEmail(email) {
      try {
        const u = await authAdmin.getUserByEmail(email);
        return { id: u.uid, email: u.email ?? null };
      } catch {
        return null;
      }
    },
    async emailDe(uid) {
      try {
        return (await authAdmin.getUser(uid)).email ?? '(sans e-mail)';
      } catch {
        return null;
      }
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
    // Écrit l'offre lue dans Stripe, en transaction : jamais de profil créé
    // (compte supprimé entre-temps), jamais d'écrasement par une lecture plus
    // ancienne. → true si l'offre est écrite.
    async ecrireOffre(uid, champs) {
      const ref = collection.doc(uid);
      return collection.firestore.runTransaction(async (transaction) => {
        const doc = await transaction.get(ref);
        if (!doc.exists) return false;
        if ((doc.data().stripeLuLe ?? 0) > champs.stripeLuLe) return false;
        transaction.update(ref, champs);
        return true;
      });
    },
    async trouverParClient(clientId) {
      const resultat = await collection.where('stripeCustomerId', '==', clientId).limit(1).get();
      return resultat.empty ? null : { id: resultat.docs[0].id, ...resultat.docs[0].data() };
    },
    async listerVie() {
      const resultat = await collection.where('vie', '==', true).get();
      return resultat.docs.map((d) => ({ id: d.id, ...d.data() }));
    },
    async compter() {
      const nombre = async (requete) => (await requete.count().get()).data().count;
      const [comptes, medium, premium, vie] = await Promise.all([
        nombre(collection),
        nombre(collection.where('plan', '==', 'medium')),
        nombre(collection.where('plan', '==', 'premium')),
        nombre(collection.where('vie', '==', true)),
      ]);
      return { comptes, gratuit: Math.max(0, comptes - medium - premium), medium, premium, vie };
    },
    // Le profil et ses sous-collections (quiz en cours).
    async supprimer(uid) {
      await collection.firestore.recursiveDelete(collection.doc(uid));
    },
    // Transaction : deux quiz commencés en même temps ne peuvent pas passer
    // tous les deux sous la limite. Le quiz en cours est créé dans la même
    // transaction que le décompte.
    async decompterQuiz(uid, calcul, enCours) {
      const ref = collection.doc(uid);
      return collection.firestore.runTransaction(async (transaction) => {
        const doc = await transaction.get(ref);
        if (!doc.exists) return null;
        const resultat = calcul(doc.data());
        if (resultat.autorise) {
          transaction.update(ref, { quotas: resultat.quotas });
          if (enCours) transaction.set(ref.collection(COLLECTION_EN_COURS).doc(enCours.galopId), enCours);
        }
        return resultat;
      });
    },
  };

  const collectionJournal = getFirestore(app).collection('admin_journal');
  const journal = {
    async ajouter(entree) {
      await collectionJournal.add(entree);
    },
    async lister(n) {
      const resultat = await collectionJournal.orderBy('date', 'desc').limit(n).get();
      return resultat.docs.map((d) => d.data());
    },
  };

  // Derniers événements Stripe reçus, pour le diagnostic de l'administration.
  const etatStripe = getFirestore(app).collection('etat_serveur').doc('stripe');
  const suivi = {
    async noterWebhook(champs) {
      await etatStripe.set(champs, { merge: true });
    },
    async lireWebhook() {
      return (await etatStripe.get()).data() ?? null;
    },
  };

  // Statistiques anonymes par question, un document par Galop.
  const collectionStats = getFirestore(app).collection('stats_questions');
  const stats = {
    async ajouter(galopId, reponses) {
      const champs = {};
      for (const { id, correcte } of reponses) {
        champs[id] = { vues: FieldValue.increment(1), ratees: FieldValue.increment(correcte ? 0 : 1) };
      }
      await collectionStats.doc(galopId).set(champs, { merge: true });
    },
    async lire(galopId) {
      return (await collectionStats.doc(galopId).get()).data() ?? {};
    },
  };

  // Statuts de relecture (lus par l'app, écrits par l'administration).
  const collectionStatuts = getFirestore(app).collection('statuts_contenu');
  const statuts = {
    async definir(galopId, valeurs) {
      await collectionStatuts.doc(galopId).set(valeurs, { merge: true });
    },
    async lire(galopId) {
      return (await collectionStatuts.doc(galopId).get()).data() ?? {};
    },
  };

  // Corrections et questions ajoutées en ligne (lues par l'app).
  const collectionCorrections = getFirestore(app).collection('corrections_contenu');
  const corrections = {
    async lire(galopId) {
      return (await collectionCorrections.doc(galopId).get()).data() ?? {};
    },
    async definir(galopId, id, valeur) {
      await collectionCorrections.doc(galopId).set({ [id]: valeur }, { merge: true });
    },
    async supprimer(galopId, id) {
      await collectionCorrections.doc(galopId).set({ [id]: FieldValue.delete() }, { merge: true });
    },
  };

  return { auth, profils, journal, suivi, stats, statuts, corrections };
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
