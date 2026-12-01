import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/depot_contenu.dart';
import '../data/depot_local.dart';
import '../comptes/api_abonnement.dart';
import '../comptes/profil_compte.dart';
import '../comptes/service_compte.dart';
import '../data/donnees_locales.dart';
import '../domain/contenu_galop.dart';
import '../domain/galop.dart';
import '../domain/offre.dart';
import '../domain/progression.dart';
import '../domain/quiz_en_cours.dart';
import '../domain/quota.dart';
import '../domain/repetition.dart';
import '../domain/session_quiz.dart';

/// Montre les questions et fiches pas encore publiées. Vrai par défaut en
/// debug ; en release, uniquement avec --dart-define=INCLURE_BROUILLONS=true.
const inclureBrouillons = bool.fromEnvironment('INCLURE_BROUILLONS', defaultValue: kDebugMode);

final depotContenuProvider = Provider<DepotContenu>((ref) => DepotContenuAssets());

/// Remplacé dans main() par un dépôt branché sur SharedPreferences.
/// Par défaut (tests) : en mémoire.
final depotLocalProvider = Provider<DepotLocal>((ref) => DepotLocal(StockageMemoire()));

final horlogeProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final contenuProvider = FutureProvider.family<ContenuGalop?, Galop>(
  (ref, galop) => ref.watch(depotContenuProvider).charger(galop),
);

class GalopViseNotifier extends Notifier<Galop> {
  @override
  Galop build() => Galop(ref.read(depotLocalProvider).donnees.galopVise);

  void choisir(Galop galop) {
    ref.read(depotLocalProvider).modifier((d) => d.copyWith(galopVise: galop.niveau));
    state = galop;
  }
}

final galopViseProvider = NotifierProvider<GalopViseNotifier, Galop>(GalopViseNotifier.new);

/// Service de comptes : remplacé dans main() par Firebase quand il est
/// configuré. Par défaut (tests) : pas de compte.
final serviceCompteProvider = Provider<ServiceCompte>((ref) => const ServiceCompteAbsent());

final apiAbonnementProvider = Provider<ApiAbonnement>((ref) => ApiAbonnement());

/// Compte connecté, ou `null`.
final compteProvider = StreamProvider<CompteConnecte?>((ref) async* {
  final service = ref.watch(serviceCompteProvider);
  yield service.actuel;
  yield* service.changements;
});

/// Profil Galop du compte connecté (plan compris), lu en direct dans
/// Firestore : il change dès que le webhook Stripe l'a mis à jour.
final profilProvider = StreamProvider<ProfilCompte?>((ref) {
  final compte = ref.watch(compteProvider).valueOrNull;
  if (compte == null) return Stream.value(null);
  return ref.watch(serviceCompteProvider).profil(compte.id);
});

/// Niveau d'offre en vigueur : celui du profil, mis à jour uniquement par le
/// webhook Stripe. Sans compte : Gratuit. L'app n'a aucun
/// moyen de le changer elle-même.
final offreProvider = Provider<NiveauOffre>((ref) {
  return ref.watch(profilProvider).valueOrNull?.plan ?? NiveauOffre.gratuit;
});

class TrancheAgeNotifier extends Notifier<TrancheAge?> {
  @override
  TrancheAge? build() => ref.read(depotLocalProvider).donnees.trancheAge;

  void choisir(TrancheAge tranche) {
    ref.read(depotLocalProvider).modifier((d) => d.copyWith(trancheAge: tranche));
    state = tranche;
  }
}

final trancheAgeProvider = NotifierProvider<TrancheAgeNotifier, TrancheAge?>(TrancheAgeNotifier.new);

class Historique {
  const Historique({
    this.quiz = const [],
    this.reponses = const [],
    this.revisions = const {},
    this.enCours = const {},
  });

  final List<QuizTermine> quiz;
  final List<ReponseDonnee> reponses;
  final Map<String, EtatRevision> revisions;

  /// Quiz commencés, à reprendre (un par Galop au plus).
  final Map<String, QuizEnCours> enCours;

  Historique avecEnCours(Map<String, QuizEnCours> enCours) =>
      Historique(quiz: quiz, reponses: reponses, revisions: revisions, enCours: enCours);
}

/// Quiz terminés, réponses et révisions, sauvegardés sur le téléphone.
class HistoriqueNotifier extends Notifier<Historique> {
  @override
  Historique build() {
    final d = ref.read(depotLocalProvider).donnees;
    return Historique(quiz: d.quiz, reponses: d.reponses, revisions: d.revisions, enCours: d.enCours);
  }

  void enregistrer(SessionQuiz session, DateTime le) {
    final nouvelles = session.reponsesDonnees(le);
    final apres = ref.read(depotLocalProvider).modifier((d) => d.copyWith(
          // Une session de révision ne compte pas comme un quiz (quota).
          quiz: session.estRevision ? d.quiz : [...d.quiz, session.resultat(le)],
          reponses: [...d.reponses, ...nouvelles],
          revisions: mettreAJourRevisions(d.revisions, nouvelles),
          // Terminé : il n'y a plus rien à reprendre pour ce Galop.
          enCours: session.seReprend ? ({...d.enCours}..remove(session.galopId)) : d.enCours,
        ));
    state = Historique(quiz: apres.quiz, reponses: apres.reponses, revisions: apres.revisions, enCours: apres.enCours);
  }

  /// Garde le quiz en cours après chaque réponse, pour le reprendre plus
  /// tard à la question suivante. Terminé, il est retiré.
  void sauverEnCours(SessionQuiz session, DateTime le) {
    if (!session.seReprend) return;
    final apres = ref.read(depotLocalProvider).modifier((d) {
      final enCours = {...d.enCours};
      if (session.estTerminee) {
        enCours.remove(session.galopId);
      } else {
        enCours[session.galopId] = QuizEnCours.depuisSession(session, le);
      }
      return d.copyWith(enCours: enCours);
    });
    state = state.avecEnCours(apres.enCours);
  }

  /// Abandonne le quiz en cours de ce Galop (il reste décompté).
  void abandonnerEnCours(String galopId) {
    final apres = ref.read(depotLocalProvider).modifier((d) => d.copyWith(enCours: {...d.enCours}..remove(galopId)));
    state = state.avecEnCours(apres.enCours);
  }
}

final historiqueProvider =
    NotifierProvider<HistoriqueNotifier, Historique>(HistoriqueNotifier.new);
