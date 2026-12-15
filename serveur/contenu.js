// Statistiques anonymes des questions et statuts de relecture du contenu.
//
// - stats_questions/{galopId} : { [questionId]: { vues, ratees } }, sans
//   aucun identifiant d'élève ; sert à repérer les questions mal comprises.
// - statuts_contenu/{galopId} : { [id]: 'brouillon' | 'relue' | 'publiee' |
//   'retiree' } ; écrit par l'administration, lu par l'app (lecture publique)
//   pour publier une question ou une fiche sans nouvelle version de l'app.

import { galopValide } from './quota.js';

export const STATUTS = ['brouillon', 'relue', 'publiee', 'retiree'];

/** Identifiant de question ou de fiche écrite du Galop n (« g3-pied-sole »). */
function idDuGalop(id, galopId) {
  const n = galopId.slice(-1);
  return typeof id === 'string' && id.length <= 120 && new RegExp(`^g${n}-[a-z0-9-]+$`).test(id);
}

/**
 * Corps de POST /api/statistiques : { galopId, reponses: [{ id, correcte }] }.
 * → { galopId, reponses } (une réponse par question au plus), ou null.
 */
export function lireStatistiques(corps) {
  if (!corps || !galopValide(corps.galopId) || !Array.isArray(corps.reponses)) return null;
  if (corps.reponses.length < 1 || corps.reponses.length > 60) return null;
  const vues = new Map();
  for (const r of corps.reponses) {
    if (!r || !idDuGalop(r.id, corps.galopId) || typeof r.correcte !== 'boolean') return null;
    vues.set(r.id, r.correcte);
  }
  return { galopId: corps.galopId, reponses: [...vues].map(([id, correcte]) => ({ id, correcte })) };
}

/**
 * Action d'administration statutsDefinir : { galopId, statuts: { id: statut } }.
 * → { galopId, statuts } ou { erreur }.
 */
export function validerStatuts(corps) {
  if (!corps || !galopValide(corps.galopId)) return { erreur: 'Galop inconnu.' };
  const entrees = Object.entries(corps.statuts ?? {});
  if (entrees.length < 1 || entrees.length > 1000) return { erreur: 'Aucun statut à enregistrer.' };
  for (const [id, statut] of entrees) {
    if (!idDuGalop(id, corps.galopId)) return { erreur: `Identifiant invalide : ${id}` };
    if (!STATUTS.includes(statut)) return { erreur: `Statut invalide : ${statut}` };
  }
  return { galopId: corps.galopId, statuts: Object.fromEntries(entrees) };
}

/**
 * Questions les plus ratées : taux d'échec décroissant, au moins [minimum]
 * réponses. → [{ id, vues, ratees, taux }]
 */
export function plusRatees(stats, minimum = 5) {
  return Object.entries(stats ?? {})
    .filter(([, s]) => Number.isInteger(s?.vues) && s.vues >= minimum)
    .map(([id, s]) => ({ id, vues: s.vues, ratees: s.ratees ?? 0, taux: Math.round(((s.ratees ?? 0) / s.vues) * 100) }))
    .sort((a, b) => b.taux - a.taux || b.vues - a.vues);
}
