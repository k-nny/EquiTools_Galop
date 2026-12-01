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
export function decompter(profil, galopId, mois) {
  const plan = Object.hasOwn(LIMITES, profil?.plan) ? profil.plan : 'gratuit';
  const limite = LIMITES[plan];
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
