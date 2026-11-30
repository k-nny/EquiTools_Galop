// Fonction Vercel : /api/supprimer-compte (logique dans serveur/handlers.js).
import { fonction } from '../serveur/dependances.js';
import { creerSuppressionCompte } from '../serveur/handlers.js';

export default fonction(creerSuppressionCompte);
