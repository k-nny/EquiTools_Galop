import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/depot_contenu.dart';
import '../domain/contenu_galop.dart';
import '../domain/galop.dart';
import '../domain/offre.dart';
import '../domain/progression.dart';
import '../domain/quota.dart';
import '../domain/session_quiz.dart';

/// Montre les questions et fiches pas encore publiées. Vrai par défaut en
/// debug ; en release, uniquement avec --dart-define=INCLURE_BROUILLONS=true.
const inclureBrouillons = bool.fromEnvironment('INCLURE_BROUILLONS', defaultValue: kDebugMode);

final depotContenuProvider = Provider<DepotContenu>((ref) => DepotContenuAssets());

final horlogeProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final contenuProvider = FutureProvider.family<ContenuGalop?, Galop>(
  (ref, galop) => ref.watch(depotContenuProvider).charger(galop),
);

class GalopViseNotifier extends Notifier<Galop> {
  @override
  Galop build() => Galop.cavalier.first;

  void choisir(Galop galop) => state = galop;
}

final galopViseProvider = NotifierProvider<GalopViseNotifier, Galop>(GalopViseNotifier.new);

/// Lot 1 : le niveau d'offre est simulé depuis l'écran Réglages.
/// Les achats intégrés (RevenueCat) le remplaceront.
class OffreNotifier extends Notifier<NiveauOffre> {
  @override
  NiveauOffre build() => NiveauOffre.gratuit;

  void simuler(NiveauOffre niveau) => state = niveau;
}

final offreProvider = NotifierProvider<OffreNotifier, NiveauOffre>(OffreNotifier.new);

class Historique {
  const Historique({this.quiz = const [], this.reponses = const []});

  final List<QuizTermine> quiz;
  final List<ReponseDonnee> reponses;
}

/// Lot 1 : historique en mémoire, perdu à la fermeture de l'app.
/// La sauvegarde locale puis Supabase arrivent au lot 2.
class HistoriqueNotifier extends Notifier<Historique> {
  @override
  Historique build() => const Historique();

  void enregistrer(SessionQuiz session, DateTime le) {
    state = Historique(
      quiz: [...state.quiz, session.resultat(le)],
      reponses: [...state.reponses, ...session.reponsesDonnees(le)],
    );
  }
}

final historiqueProvider =
    NotifierProvider<HistoriqueNotifier, Historique>(HistoriqueNotifier.new);
