// Quota de quiz, compté sur le serveur (champ `quotas` du profil Firestore,
// que l'app ne peut pas écrire : voir firestore.rules).
//
// Un quiz est décompté dès sa première réponse (POST /api/quiz-commence).
// Les limites suivent les offres de l'app (lib/domain/offre.dart).

/** Quiz par Galop et par mois ; null = illimité. */
export const LIMITES = { gratuit: 1, medium: 3, premium: null };

/** Identifiants des Galops (lib/domain/galop.dart). */
const GALOP = /^cavalier-[1-7]$/;

export function galopValide(galopId) {
  return typeof galopId === 'string' && GALOP.test(galopId);
}

/** Mois en cours, heure de Paris, au format « 2026-12 ». */
export function moisDe(date) {
  const parties = new Intl.DateTimeFormat('fr-FR', {
    timeZone: 'Europe/Paris',
    year: 'numeric',
    month: '2-digit',
  }).formatToParts(date);
  const annee = parties.find((p) => p.type === 'year').value;
  const mois = parties.find((p) => p.type === 'month').value;
  return `${annee}-${mois}`;
}

/**
 * Décide si un nouveau quiz peut commencer, et calcule le nouveau compteur.
 * Ne garde que le mois en cours : les anciens mois sont effacés.
 * → { autorise, utilises, limite, restants, quotas }
 */
export function decompter(profil, galopId, mois, { examen = false } = {}) {
  // Premium à vie (accordé par l'admin) : comme Premium, sans abonnement.
  const plan = profil?.vie === true ? 'premium' : Object.hasOwn(LIMITES, profil?.plan) ? profil.plan : 'gratuit';
  const limite = LIMITES[plan];
  // L'examen blanc est réservé à Medium et Premium : vérifié ici, pas
  // seulement dans l'app.
  if (examen && plan === 'gratuit') {
    return { autorise: false, offreInsuffisante: true, utilises: 0, limite, restants: 0, quotas: null };
  }
  const duMois = { ...(profil?.quotas?.[mois] ?? {}) };
  const utilises = Number.isInteger(duMois[galopId]) ? duMois[galopId] : 0;

  if (limite !== null && utilises >= limite) {
    return { autorise: false, utilises, limite, restants: 0, quotas: null };
  }
  duMois[galopId] = utilises + 1;
  return {
    autorise: true,
    utilises: utilises + 1,
    limite,
    restants: limite === null ? null : limite - utilises - 1,
    quotas: { [mois]: duMois },
  };
}

/**
 * Lit le quiz envoyé par l'app au début (POST /api/quiz-commence) :
 * { galopId, periode, questions: [identifiants] }.
 * → { galopId, periode, questions } ou null si invalide.
 */
export function lireDebutQuiz(corps) {
  if (!corps || !galopValide(corps.galopId)) return null;
  const { periode, questions } = corps;
  if (!Number.isInteger(periode) || periode < 0 || periode > 100000) return null;
  if (!Array.isArray(questions) || questions.length < 1 || questions.length > 50) return null;
  if (!questions.every((id) => typeof id === 'string' && id.length >= 1 && id.length <= 120)) return null;
  if (new Set(questions).size !== questions.length) return null;
  const examen = corps.examen === true;
  // Défi chrono : compte comme un quiz, mais ne se reprend pas (pas de quiz en cours).
  const chrono = corps.chrono === true && !examen;
  return { galopId: corps.galopId, periode, questions, examen, chrono };
}

/**
 * Quiz en cours créé par le serveur quand le quiz est décompté :
 * profils/{uid}/enCours/{galopId}. L'app peut seulement y ajouter des
 * réponses (règles Firestore), le supprimer à la fin ou à l'abandon.
 */
export function nouveauQuizEnCours({ galopId, periode, questions, examen }, maintenant) {
  const quiz = { galopId, periode, questions, reponses: {}, misAJourLe: maintenant.toISOString() };
  // Examen blanc : l'app le reprend en mode examen (corrigé à la fin).
  if (examen === true) quiz.examen = true;
  return quiz;
}
