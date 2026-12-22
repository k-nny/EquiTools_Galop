# EquiTools Galop

App mobile de révision de la théorie des Galops FFE (1 à 7), dans la gamme EquiTools avec Dressage et GPS. Cahier des charges : document « EquiTools Galop — Cahier des charges ».

## Versions

- **v14 (22/12/2026)** : paiement web fiable. L'offre est toujours relue dans Stripe (événements en double ou en désordre sans effet), avantages retirés dès le premier paiement refusé, jamais deux abonnements, diagnostic du paiement dans l'administration.
- **v6 à v12.6** : voir l'historique Git. Le README complet est remis à jour avec la mise au socle (v13).
- **v5 (01/12/2026)** : compte et abonnement propres à Galop (projet Firebase dédié) ; rotation hebdomadaire (formulations, questions de carrière et figures changent chaque semaine) ; questions de dessin de figure ; carrière 20 × 60 partout.
- **v4 (30/11/2026)** : comptes Firebase (Auth + Firestore) à la place de Supabase ; 303 questions plus difficiles avec réserve de mauvaises réponses ; quiz renouvelés (questions jamais vues d'abord) ; carrière 20 × 60 avec toutes les lettres ; 134 fiches.
- **v3 (30/11/2026)** : contenu des sept Galops (139 questions, 99 fiches) ; comptes Supabase ; abonnements Stripe (le niveau ne change qu'après paiement) ; suppression de compte.
- **v2.2 (30/11/2026)** : dossiers `android/`, `ios/` et `web/` complets dans le projet, icônes EquiTools Galop sur Android et iOS, nom de l'app, Flutter 3.47.9.
- **v2.1 (30/11/2026)** : déploiement Vercel (`build.sh`, `vercel.json`), version de Flutter figée dans `.flutter-version`, plus de `flutter create` pour la CI et Vercel.
- **v2 (30/11/2026)** : icône, favicon et logo ; progression sauvegardée sur le téléphone ; écran de premier lancement avec tranche d'âge ; répétition espacée en Premium.
- **v1 (30/11/2026)** : socle (quiz, fiches, progression, quotas, contenu Galop 1, schéma Supabase, CI).

## Ce que fait l'app

- premier lancement : présentation et tranche d'âge (moins de 15 ans / 15 ans ou plus), sans date de naissance ;
- choix du Galop préparé (1 à 7) ;
- quiz de 20 questions maximum, correction expliquée à chaque réponse, note sur 20 et récapitulatif des erreurs ;
- quatre types de questions : QCM, vrai/faux, remise en ordre, question sur schéma de carrière ;
- fiches de révision ;
- progression par domaine (les cinq domaines FFE) ;
- quotas Gratuit / Medium / Premium : 1, 3 ou un nombre illimité de quiz par Galop et par mois ; 5, 12 ou toutes les fiches par Galop ;
- Premium : « Révision du jour », les questions ratées reviennent à J+1, J+3, J+7 puis J+15. Ces sessions ne consomment pas de quota ;
- sauvegarde sur le téléphone (SharedPreferences) : Galop visé, tranche d'âge, offre simulée, quiz, réponses, révisions. Rien n'est envoyé en ligne ;
- comptes EquiTools Galop (Firebase Auth, projet Firebase propre à Galop : pas de compte commun avec les autres apps EquiTools) : inscription, connexion, mot de passe oublié, déconnexion, suppression du compte ; accord parental pour les moins de 15 ans ;
- quiz renouvelés : les questions jamais vues passent d'abord, puis les plus anciennes ; 4 réponses tirées à chaque fois parmi une réserve de mauvaises réponses vraisemblables ;
- rotation chaque semaine (`lib/domain/rotation.dart`, `dureeRotation`) : nouvelle formulation des questions qui en ont plusieurs, nouvelles questions de carrière et nouvelles figures à dessiner (générées, `lib/domain/generateur_carriere.dart`) ; l'accueil annonce la date de la prochaine série ;
- questions de carrière sur un 20 × 60 avec toutes les lettres (K V E S H, F P B R M, D L X I G). Aucune question en 20 × 40 : une carrière réglementaire de 20 × 40 n'a pas V, S, P, R, L ni I ;
- questions de dessin : on trace la figure au doigt (diagonale, doubler, cercle, volte, demi-volte, demi-volte renversée, serpentine) ; le tracé est comparé à la figure attendue (départ, sens, forme), avec une précision en % et la figure attendue affichée en or ;
- abonnements Medium et Premium par Stripe, sur le web. Le niveau d'offre est lu en direct dans le profil Firestore et n'est modifié que par le webhook Stripe : impossible d'en changer sans payer.

Pas encore fait :

- le contenu est lu dans `assets/contenu/` (embarqué dans l’app, il marche hors ligne) ;
- les quotas de quiz et la progression sont comptés sur le téléphone : un contrôle côté serveur viendra avec la synchronisation de la progression ;
- sur iOS et Android, pas encore d'achat dans l'app (achats intégrés des stores à prévoir) ;
- le schéma de carrière est provisoire (`lib/widgets/carriere_schema.dart`), en attendant le moteur de Dressage (`equitools_carriere`) ;
- la palette et le thème sont copiés dans `lib/design/` en attendant le package `equitools_design`.

## Icônes et logo

- Web : `web/favicon.png`, `web/icons/` et `web/manifest.json` sont dans le dépôt.
- Android et iOS : déjà dans `android/` et `ios/` ; à regénérer avec `dart run flutter_launcher_icons` depuis `assets/icon/icon-1024.png` si l'icône change.
- Le script `outils/logo/generer_logo.py` (Python + Pillow, police Montserrat) régénère toutes les images.

## Contenu

`assets/contenu/galop1.json` à `galop7.json` : 271 questions écrites et 134 fiches (environ 18 000 mots), **en brouillon**, à faire relire par un enseignant diplômé. S'y ajoutent, chaque semaine, les questions de carrière et les figures à dessiner générées (6 QCM de carrière et 3 ou 4 figures par Galop et par semaine, tirés parmi plusieurs dizaines de possibilités). Rien n'est repris des Guides fédéraux.

| Galop | Questions écrites | Dont avec une 2e formulation | Fiches |
| --- | --- | --- | --- |
| 1 | 44 | 17 | 20 |
| 2 | 36 | 15 | 19 |
| 3 | 37 | 13 | 19 |
| 4 | 40 | 13 | 19 |
| 5 | 40 | 13 | 19 |
| 6 | 38 | 13 | 19 |
| 7 | 36 | 13 | 19 |

Format d'une question à choix : `choix` contient la bonne réponse et une **réserve** de mauvaises réponses (4 à 6) ; `bonne_reponse` donne l'indice de la bonne. L'app en affiche 4, tirées à chaque fois. `variantes` (facultatif) donne d'autres formulations de l'énoncé, même réponse : une formulation différente est utilisée chaque semaine. Les questions de carrière et de dessin ne sont plus écrites à la main : elles sont générées.

Dans une fiche : paragraphes séparés par une ligne vide, intertitres commençant par `## `, listes avec `- `. Le rang des fiches fixe leur ouverture : 1 à 5 en Gratuit, 1 à 12 en Medium, toutes en Premium. Les questions et les fiches sont rédigées pour l'app, sans reprendre le texte des Guides fédéraux.

Seules les questions `publiee` s'affichent en version release. En debug, les brouillons s'affichent aussi. Pour une version de test en release :

```
flutter build web --dart-define=INCLURE_BROUILLONS=true
```

Le test `test/contenu/contenu_test.dart` vérifie chaque fichier de contenu (identifiants, bonnes réponses, rangs des fiches, lettres de carrière). Une erreur de saisie casse donc la CI, pas l'app.

## Structure

```
lib/
  domain/      règles métier pures : Galops, questions, quotas, quiz, progression, répétition espacée,
               rotation, générateur de carrière, figures/ (moteur provisoire + comparaison des dessins)
  data/        contenu embarqué et sauvegarde locale
  state/       providers Riverpod
  design/      palette et thème EquiTools
  widgets/     schéma de carrière, carrière à dessiner
  comptes/     configuration, service de comptes Firebase, appels à l'API
  features/    bienvenue, accueil, quiz, fiches, progression, offres, compte
assets/contenu/  un fichier JSON par Galop
api/           fonctions Vercel (Stripe, comptes)
serveur/       logique des fonctions et ses tests (npm test)
firestore.rules  règles Firestore du projet Galop (firebase.json pour le déploiement)
test/          domaine, sauvegarde, comptes, contenu, premier lancement
```

## Mise en place

Le projet est complet, dossiers `android/`, `ios/` et `web/` compris : plus de `flutter create`.

```
flutter pub get
flutter test
flutter run
```

Identifiants : `fr.equitools.equitools_galop` (Android), `fr.equitools.equitoolsGalop` (iOS). Les icônes Android et iOS sont déjà générées ; `dart run flutter_launcher_icons` sert seulement si l'icône change.

## Version de Flutter

Elle est figée dans `.flutter-version` (3.47.9, celle qui a créé les dossiers de plateforme), lu à la fois par la CI et par `build.sh`. Pour en changer, modifier ce seul fichier, de préférence pour la même version qu'EquiTools Dressage.

## Déploiement Vercel

Vercel n'a pas Flutter : `build.sh` installe la version de `.flutter-version`, puis compile dans `build/web`. `vercel.json` déclare ce script, le dossier de sortie, la réécriture vers `index.html` et la mise en cache.

Questions en brouillon (`INCLURE_BROUILLONS`) :

| Environnement Vercel | Brouillons affichés |
| --- | --- |
| Preview (branches) | oui |
| Production | non |

Tant que le Galop 1 n'est pas relu, la production n'affiche aucune question. Pour une démo en production, ajouter la variable d'environnement Vercel `INCLURE_BROUILLONS=true`.

## CI

`.github/workflows/ci.yml` lance l'analyse, les tests et la compilation web à chaque push sur une branche autre que `main`. Il n'utilise aucun secret et ne déploie rien. La version de Flutter (3.35.x) est à aligner sur celle de Dressage.

## Comptes et abonnements (Firebase + Stripe)

```
app Flutter ──(jeton Firebase)──▶ /api/checkout ──▶ Stripe Checkout
                                                       │ paiement
Stripe ──(événement signé)──▶ /api/webhook ──▶ relecture des abonnements dans Stripe
                                                       │
                                     Firestore profils/{uid}.plan (Firebase Admin)
app Flutter ◀── lecture en direct du profil (règles Firestore) ──
```

- Projet Firebase **propre à EquiTools Galop** : comptes et abonnements séparés de Dressage et du GPS. Profils dans la collection `profils`.
- `api/` : fonctions Vercel (`checkout`, `portail`, `webhook`, `synchroniser`, `quiz-commence`, `statistiques`, `admin`, `supprimer-compte`). Logique dans `serveur/`, testée par `npm test` (faux Stripe et faux Firebase, vraie vérification de signature).
- **Un événement Stripe n'est qu'un signal** (`serveur/abonnement.js`) : le serveur relit les abonnements du client et écrit l'état trouvé. La même relecture sert au retour du paiement, au retour du portail, au bouton « Actualiser mon offre », et au début d'un quiz si la période payée est passée.
- Champs du profil écrits par le serveur : `plan`, `planFinLe`, `planResilie`, `planImpaye`, `stripeCustomerId`, `stripeSubscriptionId`, `stripeLuLe` (heure de lecture : une lecture ancienne n'écrase pas une récente).
- **Paiement refusé** (`past_due`, `unpaid`) : retour en Gratuit tout de suite, sans supprimer de données. L'offre revient seule quand la facture est réglée.
- Événements du webhook : `checkout.session.completed`, `customer.subscription.created`, `customer.subscription.updated`, `customer.subscription.deleted`, `invoice.paid`, `invoice.payment_failed`.
- Administration → Résumé → « Vérifier le paiement » : contrôle les prix, le webhook, le portail et le dernier événement reçu.
- `firestore.rules` (et `firebase.json`) : règles du projet, à déployer avec `firebase deploy --only firestore:rules`. L'app peut créer son profil en Gratuit et changer son pseudo, rien d'autre ; le plan et les champs Stripe ne sont écrits que par le serveur ; tout le reste est fermé.
- « Supprimer mon compte » résilie l'abonnement, efface le profil puis le compte Firebase.

### Configuration Firebase de l'app

`lib/firebase_options.dart` est un modèle. Le remplacer par le fichier généré :

```
flutterfire configure --project=<projet Firebase EquiTools Galop>
```

En attendant, la version web se configure avec les variables Vercel ci-dessous (valeurs publiques de l'app web Firebase).

### Variables d'environnement Vercel

| Variable | Où la trouver | Utilisée par |
| --- | --- | --- |
| `FIREBASE_WEB_API_KEY`, `FIREBASE_WEB_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_AUTH_DOMAIN` | Console Firebase → Paramètres du projet → Vos applications → app web | build de l'app web |
| `FIREBASE_PROJECT_ID` | Console Firebase → Paramètres du projet | build et API |
| `FIREBASE_CLIENT_EMAIL`, `FIREBASE_PRIVATE_KEY` | Paramètres du projet → Comptes de service → Générer une clé privée (fichier JSON : `client_email`, `private_key`) | API seulement, **secret** |
| `STRIPE_SECRET_KEY` | Stripe → Développeurs → Clés (`sk_test_…`) | API, **secret** |
| `STRIPE_WEBHOOK_SECRET` | Stripe → Webhooks → point de terminaison (`whsec_…`) | API, **secret** |
| `STRIPE_PRICE_MEDIUM_MENSUEL`, `STRIPE_PRICE_MEDIUM_ANNUEL`, `STRIPE_PRICE_PREMIUM_MENSUEL`, `STRIPE_PRICE_PREMIUM_ANNUEL` | Stripe → Catalogue → prix (`price_…`) | API |
| `APP_URL` | l'adresse du site, sans `/` final (ignorée sur les aperçus : le retour se fait sur le même aperçu) | API (retours de Stripe) |
| `STRIPE_PORTAIL_CONFIG` (facultatif) | identifiant `bpc_…` d'un portail propre à Galop, si le compte Stripe sert à plusieurs applis | API |

Les secrets ne vont que dans Vercel, jamais dans le dépôt.

## Moteur de figures

`lib/domain/figures/figure_reprise.dart` contient un **moteur provisoire** (lignes, cercles, voltes, demi-voltes, demi-voltes renversées, serpentines), en mètres, dans le repère de la carrière (x de 0 à 20, y de C à A). Il sera remplacé par le moteur d'EquiTools Dressage : il suffira que chaque figure renvoie, via `points()`, l'échantillonnage du `Path` du moteur Dressage. La comparaison (`comparaison.dart`) et l'écran de dessin n'en dépendent pas.

La comparaison rééchantillonne les deux tracés (64 points), mesure l'écart moyen point à point (qui tient compte du départ et du sens) et l'écart de forme. Réussi si l'écart moyen est inférieur à 2,5 m dans une carrière de 20 m de large ; précision 100 % sous 1 m, 0 % au-delà de 6 m.
