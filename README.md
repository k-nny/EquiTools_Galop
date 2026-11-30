# EquiTools Galop

App mobile de révision de la théorie des Galops FFE (1 à 7), dans la gamme EquiTools avec Dressage et GPS. Cahier des charges : document « EquiTools Galop — Cahier des charges ».

## Versions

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
- niveau d'offre **simulé** depuis le bouton en haut à droite (pas encore de paiement).

Pas encore fait :

- le contenu est lu dans `assets/contenu/`, pas encore dans Supabase ;
- pas de comptes, en attendant la décision sur le compte EquiTools commun ;
- le schéma de carrière est provisoire (`lib/widgets/carriere_schema.dart`), en attendant le moteur de Dressage (`equitools_carriere`) ;
- la palette et le thème sont copiés dans `lib/design/` en attendant le package `equitools_design`.

## Icônes et logo

- Web : `web/favicon.png`, `web/icons/` et `web/manifest.json` sont dans le dépôt.
- Android et iOS : déjà dans `android/` et `ios/` ; à regénérer avec `dart run flutter_launcher_icons` depuis `assets/icon/icon-1024.png` si l'icône change.
- Le script `outils/logo/generer_logo.py` (Python + Pillow, police Montserrat) régénère toutes les images.

## Contenu

`assets/contenu/galop1.json` contient 22 questions et 6 fiches **en brouillon**, à faire relire par un enseignant diplômé. Les questions et les fiches sont rédigées pour l'app, sans reprendre le texte des Guides fédéraux.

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
  features/    bienvenue, accueil, quiz, fiches, progression, réglages
assets/contenu/  un fichier JSON par Galop
supabase/migrations/  schéma de base avec règles d'accès (RLS)
test/          domaine, sauvegarde, contenu, premier lancement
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

## Supabase

Appliquer la migration sur le projet de **développement** uniquement :

```
supabase link --project-ref <ref-dev>
supabase db push
```

`user_id` correspond au `sub` du jeton, ce qui fonctionne avec Supabase Auth comme avec Firebase Auth en fournisseur tiers. Le plan d'abonnement ne peut pas être modifié par l'utilisateur ; seul le webhook RevenueCat, avec la clé de service, peut le changer.
