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
  return ref.watch(profilProvider).valueOrNull?.niveau ?? NiveauOffre.gratuit;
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
  });

  final List<QuizTermine> quiz;
  final List<ReponseDonnee> reponses;
  final Map<String, EtatRevision> revisions;
}

/// Quiz terminés, réponses et révisions, sauvegardés sur le téléphone.
class HistoriqueNotifier extends Notifier<Historique> {
  @override
  Historique build() {
    final d = ref.read(depotLocalProvider).donnees;
    return Historique(quiz: d.quiz, reponses: d.reponses, revisions: d.revisions);
  }

  void enregistrer(SessionQuiz session, DateTime le) {
    final nouvelles = session.reponsesDonnees(le);
    final apres = ref.read(depotLocalProvider).modifier((d) => d.copyWith(
          // Une session de révision ne compte pas comme un quiz (quota).
          quiz: session.estRevision ? d.quiz : [...d.quiz, session.resultat(le)],
          reponses: [...d.reponses, ...nouvelles],
          revisions: mettreAJourRevisions(d.revisions, nouvelles),
        ));
    state = Historique(quiz: apres.quiz, reponses: apres.reponses, revisions: apres.revisions);
  }
}

/// Quiz commencés du compte connecté, par Galop (lus en direct dans
/// Firestore) : on les reprend sur n'importe quel appareil.
final quizEnCoursProvider = StreamProvider<Map<String, QuizEnCours>>((ref) {
  final compte = ref.watch(compteProvider).valueOrNull;
  if (compte == null) return Stream.value(const {});
  return ref.watch(serviceCompteProvider).quizEnCours(compte.id);
});

final historiqueProvider =
    NotifierProvider<HistoriqueNotifier, Historique>(HistoriqueNotifier.new);
