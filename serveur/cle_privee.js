// Remise en forme de FIREBASE_PRIVATE_KEY, telle qu'on la colle dans Vercel.
// Accepte : la valeur avec ou sans guillemets, avec des « \n » (simples ou
// doublés), avec de vrais retours à la ligne (Windows compris), ou même tout
// le fichier JSON du compte de service.

const DEBUT = '-----BEGIN PRIVATE KEY-----';
const FIN = '-----END PRIVATE KEY-----';

export function normaliserClePrivee(brut) {
  let cle = String(brut ?? '').trim();

  // Fichier JSON complet collé par erreur : on prend private_key.
  if (cle.startsWith('{')) {
    try {
      cle = String(JSON.parse(cle).private_key ?? '');
    } catch {
      // pas du JSON valide : on continue avec le texte tel quel
    }
  }

  // Guillemets autour de la valeur (copiée depuis le JSON).
  while (cle.length >= 2 && /^["'].*["']$/s.test(cle)) cle = cle.slice(1, -1).trim();

  cle = cle
    .replace(/\\\\n/g, '\n') // « \\n » (échappement doublé)
    .replace(/\\n/g, '\n') // « \n » littéral
    .replace(/\\r/g, '')
    .replace(/\r\n?/g, '\n');

  // On reconstruit la clé proprement : en-tête, base64 sur des lignes de
  // 64 caractères, pied. Les espaces parasites disparaissent au passage.
  const debut = cle.indexOf(DEBUT);
  const fin = cle.indexOf(FIN);
  if (debut === -1 || fin === -1 || fin < debut) {
    throw new Error(
      `FIREBASE_PRIVATE_KEY mal formée : elle doit contenir « ${DEBUT} » puis « ${FIN} ». ` +
        'Recolle la valeur private_key du fichier JSON du compte de service.',
    );
  }
  const corps = cle.slice(debut + DEBUT.length, fin).replace(/[^A-Za-z0-9+/=]/g, '');
  if (corps.length < 100) {
    throw new Error('FIREBASE_PRIVATE_KEY mal formée : le contenu de la clé est vide ou tronqué.');
  }
  const lignes = corps.match(/.{1,64}/g).join('\n');
  return `${DEBUT}\n${lignes}\n${FIN}\n`;
}
