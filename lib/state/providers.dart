import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/depot_contenu.dart';
import '../data/depot_local.dart';
import '../comptes/api_abonnement.dart';
import '../comptes/profil_compte.dart';
import '../comptes/service_compte.dart';
import '../data/donnees_locales.dart';
import '../domain/cartes.dart';
import '../domain/contenu_galop.dart';
import '../domain/defi_chrono.dart';
import '../domain/fiche.dart';
import '../domain/lexique.dart';
import '../domain/serie.dart';
import '../domain/statut_contenu.dart';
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

/// Contenu tel qu'il est dans les fichiers de l'app.
final contenuBrutProvider = FutureProvider.family<ContenuGalop?, Galop>(
  (ref, galop) => ref.watch(depotContenuProvider).charger(galop),
);

/// Statuts de relecture enregistrés en ligne par l'administration : ils
/// publient une question ou une fiche sans nouvelle version de l'app.
abstract interface class SourceStatuts {
  Stream<Map<String, StatutContenu>> statuts(String galopId);

  /// Corrections et questions ajoutées en ligne.
  Stream<Map<String, Map<String, dynamic>>> corrections(String galopId);
}

class SourceStatutsAbsente implements SourceStatuts {
  const SourceStatutsAbsente();

  @override
  Stream<Map<String, StatutContenu>> statuts(String galopId) => Stream.value(const {});

  @override
  Stream<Map<String, Map<String, dynamic>>> corrections(String galopId) => Stream.value(const {});
}

/// Remplacé dans main() par Firestore quand Firebase est configuré.
final sourceStatutsProvider = Provider<SourceStatuts>((ref) => const SourceStatutsAbsente());

final statutsContenuProvider = StreamProvider.family<Map<String, StatutContenu>, String>(
  (ref, galopId) => ref.watch(sourceStatutsProvider).statuts(galopId),
);

/// Corrections et questions ajoutées en ligne (voir
/// [ContenuGalop.avecCorrections]).
final correctionsContenuProvider = StreamProvider.family<Map<String, Map<String, dynamic>>, String>(
  (ref, galopId) => ref.watch(sourceStatutsProvider).corrections(galopId),
);

/// Contenu d'un Galop, corrections et statuts en ligne appliqués. Tant
/// qu'ils ne sont pas arrivés, ceux des fichiers s'appliquent.
final contenuProvider = Provider.family<AsyncValue<ContenuGalop?>, Galop>((ref, galop) {
  final statuts = ref.watch(statutsContenuProvider(galop.id)).valueOrNull ?? const <String, StatutContenu>{};
  final corrections =
      ref.watch(correctionsContenuProvider(galop.id)).valueOrNull ?? const <String, Map<String, dynamic>>{};
  return ref.watch(contenuBrutProvider(galop)).whenData((c) => c?.avecCorrections(corrections).avecStatuts(statuts));
});

/// Les fiches visibles des sept Galops (recherche, liens vers une fiche
/// d'un autre Galop).
final toutesLesFichesProvider = FutureProvider<List<Fiche>>((ref) async {
  final fiches = <Fiche>[];
  for (final galop in Galop.cavalier) {
    final contenu = await ref.watch(contenuBrutProvider(galop).future);
    if (contenu == null) continue;
    final statuts = ref.watch(statutsContenuProvider(galop.id)).valueOrNull ?? const <String, StatutContenu>{};
    fiches.addAll(contenu.avecStatuts(statuts).fichesVisibles(inclureBrouillons: inclureBrouillons));
  }
  return fiches;
});

/// Fiche par identifiant, quel que soit son Galop ; `null` si elle n'existe
/// pas ou n'est pas publiée.
final ficheParIdProvider = Provider.family<Fiche?, String>((ref, id) {
  for (final f in ref.watch(toutesLesFichesProvider).valueOrNull ?? const <Fiche>[]) {
    if (f.id == id) return f;
  }
  return null;
});

/// Vocabulaire équestre (assets/contenu/lexique.json).
final lexiqueProvider = FutureProvider<List<MotLexique>>(
  (ref) => ref.watch(depotContenuProvider).chargerLexique(),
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

/// Niveau d'offre en vigueur : celui du profil, écrit uniquement par le
/// serveur à partir de Stripe. Sans compte : Gratuit. L'app n'a aucun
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

/// Affichage : thème et taille du texte.
class Reglages {
  const Reglages({this.theme = ThemeChoisi.systeme, this.tailleTexte = 1.0});

  final ThemeChoisi theme;
  final double tailleTexte;
}

class ReglagesNotifier extends Notifier<Reglages> {
  @override
  Reglages build() {
    final d = ref.read(depotLocalProvider).donnees;
    return Reglages(theme: d.theme, tailleTexte: d.tailleTexte);
  }

  void choisirTheme(ThemeChoisi theme) {
    final d = ref.read(depotLocalProvider).modifier((d) => d.copyWith(theme: theme));
    state = Reglages(theme: d.theme, tailleTexte: d.tailleTexte);
  }

  void choisirTaille(double taille) {
    final d = ref.read(depotLocalProvider).modifier((d) => d.copyWith(tailleTexte: taille));
    state = Reglages(theme: d.theme, tailleTexte: d.tailleTexte);
  }
}

final reglagesProvider = NotifierProvider<ReglagesNotifier, Reglages>(ReglagesNotifier.new);

/// Suivi personnel : fiches lues, favoris, jours de révision, examen visé.
class Suivi {
  const Suivi({
    this.fichesLues = const {},
    this.favoris = const {},
    this.joursActifs = const {},
    this.dateExamen,
    this.recordsChrono = const {},
    this.cartes = const {},
    this.badgesVus = const {},
    this.accueilVu = false,
    this.rappelActif = false,
    this.rappelHeure = 18,
  });

  final Set<String> fichesLues;
  final Set<String> favoris;
  final Set<String> joursActifs;
  final DateTime? dateExamen;
  final Map<String, RecordChrono> recordsChrono;
  final Map<String, EtatCarte> cartes;
  final Set<String> badgesVus;
  final bool accueilVu;
  final bool rappelActif;
  final int rappelHeure;
}

class SuiviNotifier extends Notifier<Suivi> {
  @override
  Suivi build() => _depuis(ref.read(depotLocalProvider).donnees);

  static Suivi _depuis(DonneesLocales d) => Suivi(
        fichesLues: d.fichesLues,
        favoris: d.favoris,
        joursActifs: d.joursActifs,
        dateExamen: d.dateExamen,
        recordsChrono: d.recordsChrono,
        cartes: d.cartes,
        badgesVus: d.badgesVus,
        accueilVu: d.accueilVu,
        rappelActif: d.rappelActif,
        rappelHeure: d.rappelHeure,
      );

  void _modifier(DonneesLocales Function(DonneesLocales) changement) {
    state = _depuis(ref.read(depotLocalProvider).modifier(changement));
  }

  /// Fiche ouverte : elle compte comme lue, et la journée comme active.
  void lire(String ficheId) {
    final le = ref.read(horlogeProvider)();
    if (state.fichesLues.contains(ficheId) && state.joursActifs.contains(cleJour(le))) return;
    _modifier((d) => d.copyWith(fichesLues: {...d.fichesLues, ficheId}, joursActifs: avecJour(d.joursActifs, le)));
  }

  void marquerNonLue(String ficheId) {
    _modifier((d) => d.copyWith(fichesLues: {...d.fichesLues}..remove(ficheId)));
  }

  void basculerFavori(String ficheId) {
    _modifier((d) {
      final favoris = {...d.favoris};
      if (!favoris.remove(ficheId)) favoris.add(ficheId);
      return d.copyWith(favoris: favoris);
    });
  }

  /// Un quiz ou une révision terminés : la journée compte dans la série.
  void activite(DateTime le) {
    if (state.joursActifs.contains(cleJour(le))) return;
    _modifier((d) => d.copyWith(joursActifs: avecJour(d.joursActifs, le)));
  }

  void fixerExamen(DateTime? date) {
    _modifier((d) => date == null ? d.copyWith(effacerDateExamen: true) : d.copyWith(dateExamen: date));
  }

  /// Enregistre un défi chrono ; renvoie vrai si c'est un nouveau record.
  bool enregistrerChrono(String galopId, RecordChrono resultat) {
    final ancien = state.recordsChrono[galopId];
    if (ancien != null && ancien.points >= resultat.points) return false;
    _modifier((d) => d.copyWith(recordsChrono: {...d.recordsChrono, galopId: resultat}));
    return true;
  }

  /// Carte de révision retournée : sue ou à revoir.
  void noterCarte(String carteId, bool sue) {
    final le = ref.read(horlogeProvider)();
    final etat = state.cartes[carteId] ?? EtatCarte(boite: 0, prochainJour: cleJour(le));
    _modifier((d) => d.copyWith(
          cartes: {...d.cartes, carteId: etat.apres(sue, le)},
          joursActifs: avecJour(d.joursActifs, le),
        ));
  }

  void marquerBadgesVus(Iterable<String> codes) {
    if (codes.every(state.badgesVus.contains)) return;
    _modifier((d) => d.copyWith(badgesVus: {...d.badgesVus, ...codes}));
  }

  void terminerAccueil() => _modifier((d) => d.copyWith(accueilVu: true));

  void reglerRappel({required bool actif, int? heure}) =>
      _modifier((d) => d.copyWith(rappelActif: actif, rappelHeure: heure));
}

final suiviProvider = NotifierProvider<SuiviNotifier, Suivi>(SuiviNotifier.new);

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
    ref.read(suiviProvider.notifier).activite(le);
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
