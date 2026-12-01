// Logique de l'administration d'EquiTools Galop (sans réseau, testée),
// reprise d'EquiTools Dressage (api/_admin.js et api/_promo.js) :
// qui est administrateur, codes promo Stripe, Premium à vie.

/**
 * Nombre attendu de comptes Premium à vie. Au-delà, l'administrateur doit
 * confirmer (comme dans Dressage).
 */
export const NB_VIE_ATTENDU = 3;

/**
 * L'administrateur est reconnu par son UID Firebase, listé dans la variable
 * ADMIN_UIDS (séparés par des virgules). Jamais par l'e-mail : quelqu'un
 * pourrait créer un compte avec l'adresse de l'administrateur avant lui.
 */
export function estAdmin(utilisateur, listeUids) {
  if (!utilisateur || typeof utilisateur.id !== 'string' || !utilisateur.id) return false;
  return String(listeUids ?? '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean)
    .includes(utilisateur.id);
}

export function emailValide(e) {
  return typeof e === 'string' && e.trim().length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(e.trim());
}

/** Code promo : 3 à 30 lettres, chiffres ou tirets, en majuscules. */
export function normaliserCode(brut) {
  const code = String(brut ?? '')
    .trim()
    .toUpperCase();
  return /^[A-Z0-9-]{3,30}$/.test(code) ? code : null;
}

/**
 * Formulaire de l'admin → paramètres Stripe (coupon + code promo).
 * → { erreur } ou { coupon, code }
 */
export function validerCodePromo(saisie, maintenant = Date.now()) {
  const c = saisie ?? {};
  const code = normaliserCode(c.code);
  if (!code) return { erreur: 'Code : 3 à 30 lettres, chiffres ou tirets.' };
  const pourcentage = Number(c.pourcentage);
  if (!Number.isFinite(pourcentage) || pourcentage <= 0 || pourcentage > 100) return { erreur: 'Réduction : de 1 à 100 %.' };
  const duree = ['once', 'forever', 'repeating'].includes(c.duree) ? c.duree : 'once';
  const mois = Number(c.mois);
  if (duree === 'repeating' && (!Number.isInteger(mois) || mois < 1 || mois > 36)) return { erreur: 'Durée : de 1 à 36 mois.' };

  const coupon = {
    percent_off: Math.round(pourcentage * 100) / 100,
    duration: duree,
    ...(duree === 'repeating' ? { duration_in_months: mois } : {}),
    name: `Galop ${code} (-${String(pourcentage).replace('.', ',')} %)`,
    metadata: { app: 'equitools-galop' },
  };
  const codeStripe = { code, metadata: { app: 'equitools-galop' } };
  if (c.maxUtilisations != null && c.maxUtilisations !== '') {
    const m = Number(c.maxUtilisations);
    if (!Number.isInteger(m) || m < 1) return { erreur: "Nombre maximal d'utilisations invalide." };
    codeStripe.max_redemptions = m;
  }
  if (c.expire != null && c.expire !== '') {
    const t = Number(c.expire);
    if (!Number.isFinite(t) || t <= maintenant) return { erreur: 'La date limite doit être dans le futur.' };
    codeStripe.expires_at = Math.floor(t / 1000);
  }
  return { coupon, code: codeStripe };
}

/** Code promo Stripe → ce que l'app affiche. */
export function vuePromo(p) {
  const c = p?.coupon ?? p?.promotion?.coupon ?? {};
  return {
    id: p.id,
    code: p.code,
    actif: !!p.active,
    pourcentage: c.percent_off ?? null,
    duree: c.duration ?? null,
    mois: c.duration_in_months ?? null,
    utilisations: p.times_redeemed ?? 0,
    maxUtilisations: p.max_redemptions ?? null,
    expire: p.expires_at ? p.expires_at * 1000 : null,
  };
}

/** Les codes de cette app seulement (le compte Stripe peut en avoir d'autres). */
export function estCodeGalop(p) {
  return p?.metadata?.app === 'equitools-galop';
}
