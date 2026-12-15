// Statistiques anonymes des questions et statuts de relecture du contenu.
//
// - stats_questions/{galopId} : { [questionId]: { vues, ratees } }, sans
//   aucun identifiant d'élève ; sert à repérer les questions mal comprises.
// - statuts_contenu/{galopId} : { [id]: 'brouillon' | 'relue' | 'publiee' |
//   'retiree' } ; écrit par l'administration, lu par l'app (lecture publique)
//   pour publier une question ou une fiche sans nouvelle version de l'app.

import { galopValide } from './quota.js';

// - corrections_contenu/{galopId} : { [questionId]: { enonce?, choix?,
//   explication? } } pour corriger une question existante, ou une question
//   complète avec « nouvelle: true » ; écrit par l'administration, lu par
//   l'app (lecture publique). Une question ajoutée reste un brouillon tant
//   qu'elle n'est pas publiée dans l'onglet Relecture.
export const DOMAINES = ['connaissances_generales', 'connaissance_cheval', 'soins_cheval', 'pratique_a_pied', 'pratique_a_cheval'];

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

/**
 * Revenus d'un mois, à partir des factures Stripe payées : totaux seulement
 * (aucun nom, aucune adresse). [factures] : liste d'objets Stripe invoice.
 * Les montants sont en centimes ; un remboursement n'est pas déduit ici.
 */
export function resumerRevenus(factures, niveauDe) {
  const resume = { paiements: 0, totalCentimes: 0, parOffre: { medium: 0, premium: 0, autre: 0 }, devise: 'eur' };
  for (const f of factures) {
    if (f.status !== 'paid' || !(f.amount_paid > 0)) continue;
    resume.paiements += 1;
    resume.totalCentimes += f.amount_paid;
    if (f.currency) resume.devise = f.currency;
    const prix = f.lines?.data?.[0]?.price?.id ?? f.lines?.data?.[0]?.pricing?.price_details?.price;
    const niveau = niveauDe(prix) ?? 'autre';
    resume.parOffre[niveau] = (resume.parOffre[niveau] ?? 0) + f.amount_paid;
  }
  return resume;
}

/** Début du mois (heure de Paris) contenant [date], en secondes Unix. */
export function debutDuMoisParis(date) {
  const [annee, mois] = new Intl.DateTimeFormat('fr-CA', { timeZone: 'Europe/Paris', year: 'numeric', month: '2-digit' })
    .format(date)
    .split('-')
    .map(Number);
  // Minuit à Paris : 23 h ou 22 h UTC la veille ; on prend la plus tôt et on corrige.
  for (const decalage of [1, 2]) {
    const essai = Date.UTC(annee, mois - 1, 1, -decalage, 0, 0);
    const heureParis = new Intl.DateTimeFormat('en-GB', { timeZone: 'Europe/Paris', hour: '2-digit', hourCycle: 'h23' }).format(essai);
    if (Number.parseInt(heureParis, 10) === 0) return Math.floor(essai / 1000);
  }
  return Math.floor(Date.UTC(annee, mois - 1, 1) / 1000);
}

function texteValide(t, min, max) {
  return typeof t === 'string' && t.trim().length >= min && t.trim().length <= max;
}

function choixValides(choix, min, max) {
  return Array.isArray(choix) && choix.length >= min && choix.length <= max && choix.every((c) => texteValide(c, 1, 160))
    && new Set(choix.map((c) => c.trim().toLowerCase())).size === choix.length;
}

/**
 * Correction d'une question existante :
 * { galopId, id, enonce?, choix?, explication? } → { galopId, id, champs } ou { erreur }.
 * Le nombre de réponses ne change pas (la bonne réponse reste à sa place).
 */
export function validerCorrection(corps) {
  if (!corps || !galopValide(corps.galopId)) return { erreur: 'Galop inconnu.' };
  if (!idDuGalop(corps.id, corps.galopId)) return { erreur: 'Identifiant de question invalide.' };
  const champs = {};
  if (corps.enonce !== undefined) {
    if (!texteValide(corps.enonce, 8, 300)) return { erreur: 'Énoncé : de 8 à 300 caractères.' };
    champs.enonce = corps.enonce.trim();
  }
  if (corps.choix !== undefined) {
    if (!choixValides(corps.choix, 2, 8)) return { erreur: 'Réponses : de 2 à 8, toutes différentes, 160 caractères au plus.' };
    champs.choix = corps.choix.map((c) => c.trim());
  }
  if (corps.explication !== undefined) {
    if (!texteValide(corps.explication, 8, 600)) return { erreur: 'Explication : de 8 à 600 caractères.' };
    champs.explication = corps.explication.trim();
  }
  if (Object.keys(champs).length === 0) return { erreur: 'Rien à corriger.' };
  return { galopId: corps.galopId, id: corps.id, champs };
}

/**
 * Nouvelle question (choix multiples ou vrai/faux), au format du contenu de
 * l'app. La bonne réponse d'un QCM est la première ; l'app mélange les
 * réponses. → { galopId, id, question } ou { erreur }.
 */
export function validerNouvelleQuestion(corps, aleatoire = Math.random) {
  if (!corps || !galopValide(corps.galopId)) return { erreur: 'Galop inconnu.' };
  if (!['qcm', 'vrai_faux'].includes(corps.type)) return { erreur: 'Type : choix multiples ou vrai/faux.' };
  if (!DOMAINES.includes(corps.domaine)) return { erreur: 'Domaine inconnu.' };
  const difficulte = corps.difficulte ?? 2;
  if (![1, 2, 3].includes(difficulte)) return { erreur: 'Difficulté : 1, 2 ou 3.' };
  if (!texteValide(corps.enonce, 8, 300)) return { erreur: 'Énoncé : de 8 à 300 caractères.' };
  if (!texteValide(corps.explication, 8, 600)) return { erreur: 'Explication : de 8 à 600 caractères.' };
  const question = {
    domaine: corps.domaine,
    type: corps.type,
    enonce: corps.enonce.trim(),
    explication: corps.explication.trim(),
    difficulte,
    statut: 'brouillon',
    nouvelle: true,
  };
  if (corps.type === 'qcm') {
    if (!choixValides(corps.choix, 4, 6)) return { erreur: 'Réponses : de 4 à 6, la bonne en premier, toutes différentes.' };
    question.choix = corps.choix.map((c) => c.trim());
    question.bonne_reponse = [0];
  } else {
    if (typeof corps.vrai !== 'boolean') return { erreur: 'Indique si l’affirmation est vraie ou fausse.' };
    question.bonne_reponse = [corps.vrai ? 0 : 1];
  }
  const n = corps.galopId.slice(-1);
  const id = `g${n}-admin-${Date.now().toString(36)}${Math.floor(aleatoire() * 1296).toString(36).padStart(2, '0')}`;
  return { galopId: corps.galopId, id, question };
}
