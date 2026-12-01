# EquiTools Galop

App mobile de révision de la théorie des Galops FFE (1 à 7), dans la gamme EquiTools avec Dressage et GPS. Cahier des charges : document « EquiTools Galop — Cahier des charges ».

## Versions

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
- comptes EquiTools (Firebase Auth, projet commun à Dressage et au GPS) : inscription, connexion, mot de passe oublié, déconnexion, effacement des données Galop ; accord parental pour les moins de 15 ans ;
- quiz renouvelés : les questions jamais vues passent d'abord, puis les plus anciennes ; 4 réponses tirées à chaque fois parmi une réserve de mauvaises réponses vraisemblables ;
- questions de carrière sur un 20 × 60 avec toutes les lettres (K V E S H, F P B R M, D L X I G) ;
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

`assets/contenu/galop1.json` à `galop7.json` : 303 questions et 134 fiches (environ 18 000 mots), **en brouillon**, à faire relire par un enseignant diplômé. Rien n'est repris des Guides fédéraux.

| Galop | Questions | Fiches |
| --- | --- | --- |
| 1 | 54 | 20 |
| 2 | 48 | 19 |
| 3 | 44 | 19 |
| 4 | 43 | 19 |
| 5 | 40 | 19 |
| 6 | 38 | 19 |
| 7 | 36 | 19 |

Format d'une question à choix : `choix` contient la bonne réponse et une **réserve** de mauvaises réponses (4 à 6) ; `bonne_reponse` donne l'indice de la bonne. L'app en affiche 4, tirées à chaque fois. Une question de carrière ajoute `figure` (`lettres_masquees`, `lettres_surlignees`, `trace`, et `carriere: "20x40"` si besoin ; 20 × 60 par défaut).

Dans une fiche : paragraphes séparés par une ligne vide, intertitres commençant par `## `, listes avec `- `. Le rang des fiches fixe leur ouverture : 1 à 5 en Gratuit, 1 à 12 en Medium, toutes en Premium. Les questions et les fiches sont rédigées pour l'app, sans reprendre le texte des Guides fédéraux.

Seules les questions `publiee` s'affichent en version release. En debug, les brouillons s'affichent aussi. Pour une version de test en release :

```
flutter build web --dart-define=INCLURE_BROUILLONS=true
```

Le test `test/contenu/contenu_test.dart` vérifie chaque fichier de contenu (identifiants, bonnes réponses, rangs des fiches, lettres de carrière). Une erreur de saisie casse donc la CI, pas l'app.

## Structure

```
lib/
  domain/      règles métier pures : Galops, questions, quotas, quiz, progression, répétition espacée
  data/        contenu embarqué et sauvegarde locale
  state/       providers Riverpod
  design/      palette et thème EquiTools
  widgets/     schéma de carrière
  comptes/     configuration, service de comptes Firebase, appels à l'API
  features/    bienvenue, accueil, quiz, fiches, progression, offres, compte
assets/contenu/  un fichier JSON par Galop
api/           fonctions Vercel (Stripe, comptes)
serveur/       logique des fonctions et ses tests (npm test)
firebase/      règles Firestore de Galop, à ajouter au projet commun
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
Stripe ──(événement signé)──▶ /api/webhook ──▶ Firestore galop_profils/{uid}.plan (Firebase Admin)
app Flutter ◀── lecture en direct du profil (règles Firestore) ──
```

- Projet Firebase **commun** à Dressage et au GPS : un seul compte EquiTools. Les données de Galop sont dans la collection `galop_profils`.
- `api/` : fonctions Vercel (`checkout`, `portail`, `webhook`, `supprimer-donnees`). Logique dans `serveur/`, testée par `npm test` (21 tests, faux Stripe et faux Firebase, vraie vérification de signature).
- `firebase/firestore.rules.galop` : règles à **ajouter** à celles du projet. L'app peut créer son profil en Gratuit et changer son pseudo, rien d'autre ; le plan et les champs Stripe ne sont écrits que par le serveur.
- « Supprimer mes données Galop » résilie l'abonnement et efface le profil Galop, mais garde le compte EquiTools (utilisé par Dressage et le GPS).

### Configuration Firebase de l'app

`lib/firebase_options.dart` est un modèle. Le remplacer par le fichier généré :

```
flutterfire configure --project=<projet Firebase EquiTools>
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
| `APP_URL` | l'adresse du site, sans `/` final | API (retours de Stripe) |

Les secrets ne vont que dans Vercel, jamais dans le dépôt.
