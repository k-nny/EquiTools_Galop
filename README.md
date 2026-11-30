# EquiTools Galop

App mobile de révision de la théorie des Galops FFE (1 à 7), dans la gamme EquiTools avec Dressage et GPS. Cahier des charges : document « EquiTools Galop — Cahier des charges ».

## Versions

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
- comptes (Supabase Auth) : inscription, connexion, mot de passe oublié, déconnexion, suppression du compte ; accord parental pour les moins de 15 ans ;
- abonnements Medium et Premium par Stripe, sur le web. Le niveau d'offre est lu dans le profil et n'est modifié que par le webhook Stripe : impossible d'en changer sans payer.

Pas encore fait :

- le contenu est lu dans `assets/contenu/`, pas encore dans Supabase ;
- les quotas de quiz sont comptés sur le téléphone : un contrôle côté serveur viendra avec la synchronisation de la progression ;
- sur iOS et Android, pas encore d'achat dans l'app (achats intégrés des stores à prévoir) ;
- le schéma de carrière est provisoire (`lib/widgets/carriere_schema.dart`), en attendant le moteur de Dressage (`equitools_carriere`) ;
- la palette et le thème sont copiés dans `lib/design/` en attendant le package `equitools_design`.

## Icônes et logo

- Web : `web/favicon.png`, `web/icons/` et `web/manifest.json` sont dans le dépôt.
- Android et iOS : déjà dans `android/` et `ios/` ; à regénérer avec `dart run flutter_launcher_icons` depuis `assets/icon/icon-1024.png` si l'icône change.
- Le script `outils/logo/generer_logo.py` (Python + Pillow, police Montserrat) régénère toutes les images.

## Contenu

`assets/contenu/galop1.json` à `galop7.json` : 139 questions et 99 fiches (14 à 15 par Galop), **en brouillon**, à faire relire par un enseignant diplômé.

| Galop | Questions | Fiches |
| --- | --- | --- |
| 1 | 30 | 15 |
| 2 | 18 | 14 |
| 3 | 18 | 14 |
| 4 | 19 | 14 |
| 5 | 18 | 14 |
| 6 | 18 | 14 |
| 7 | 18 | 14 |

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
  comptes/     configuration, service de comptes Supabase, appels à l'API
  features/    bienvenue, accueil, quiz, fiches, progression, offres, compte
assets/contenu/  un fichier JSON par Galop
api/           fonctions Vercel (Stripe, comptes)
serveur/       logique des fonctions et ses tests (npm test)
supabase/migrations/  schéma de base, comptes et Stripe, règles d'accès (RLS)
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

## Comptes et abonnements

```
app Flutter ──(jeton Supabase)──▶ /api/checkout ──▶ Stripe Checkout
                                                       │ paiement
Stripe ──(événement signé)──▶ /api/webhook ──▶ profils.plan (clé de service)
app Flutter ◀── lecture du profil (RLS) ── Supabase
```

- `api/` : fonctions Vercel (`checkout`, `portail`, `webhook`, `supprimer-compte`). La logique est dans `serveur/`, testée par `npm test` (20 tests, faux Stripe et faux Supabase, vraie vérification de signature).
- `profils.plan` n'est modifiable ni par l'app ni par l'utilisateur (droits SQL) : seul le webhook, avec la clé de service, le change.
- Un utilisateur déjà abonné est envoyé vers le portail Stripe (changer d'offre, résilier) : jamais deux abonnements en parallèle.

### Variables d'environnement Vercel

| Variable | Où la trouver | Utilisée par |
| --- | --- | --- |
| `SUPABASE_URL` | Supabase → Project Settings → API | app (build) et API |
| `SUPABASE_ANON_KEY` | Supabase → API → clé `anon` (publique) | app (build) |
| `SUPABASE_SERVICE_ROLE_KEY` | Supabase → API → clé `service_role` (secrète) | API seulement |
| `STRIPE_SECRET_KEY` | Stripe → Développeurs → Clés (`sk_test_…`) | API |
| `STRIPE_WEBHOOK_SECRET` | Stripe → Webhooks → point de terminaison (`whsec_…`) | API |
| `STRIPE_PRICE_MEDIUM_MENSUEL`, `STRIPE_PRICE_MEDIUM_ANNUEL`, `STRIPE_PRICE_PREMIUM_MENSUEL`, `STRIPE_PRICE_PREMIUM_ANNUEL` | Stripe → Catalogue → prix (`price_…`) | API |
| `APP_URL` | l'adresse du site, sans `/` final | API (retours de Stripe) |

Les secrets ne vont que dans Vercel, jamais dans le dépôt.

## Supabase

Appliquer les migrations dans l'ordre, sur le projet de **développement** d'abord :

```
supabase link --project-ref <ref-dev>
supabase db push
```

(ou copier-coller les deux fichiers de `supabase/migrations/` dans l'éditeur SQL, dans l'ordre).

Le profil est créé par un déclencheur à l'inscription. `user_id` correspond au `sub` du jeton.
