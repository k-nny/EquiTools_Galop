import 'package:equitools_galop/comptes/profil_compte.dart';
import 'package:equitools_galop/comptes/service_compte.dart';
import 'package:equitools_galop/data/donnees_locales.dart';
import 'package:equitools_galop/domain/offre.dart';
import 'package:equitools_galop/domain/quiz_en_cours.dart';
import 'package:equitools_galop/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Service de test : un compte connecté dont le profil Firestore porte [plan].
class ServiceFaux implements ServiceCompte {
  ServiceFaux(this.plan);

  final String plan;

  @override
  bool get disponible => true;

  @override
  CompteConnecte? get actuel => const CompteConnecte(id: 'u1', email: 'a@b.fr');

  @override
  Stream<CompteConnecte?> get changements => const Stream.empty();

  @override
  Stream<ProfilCompte?> profil(String uid) => Stream.value(
        ProfilCompte.depuisDocument(uid, {'pseudo': 'Kenny', 'plan': plan, 'trancheAge': '15_plus'}),
      );

  @override
  Future<String> jeton() async => 'jeton';

  @override
  Future<void> connecter({
    required String email,
    required String motDePasse,
    required TrancheAge trancheAge,
  }) async {}

  @override
  Future<void> deconnecter() async {}

  @override
  Stream<Map<String, QuizEnCours>> quizEnCours(String uid) => Stream.value(const {});

  @override
  Future<void> sauverReponses(String uid, QuizEnCours quiz) async {}

  @override
  Future<void> supprimerQuizEnCours(String uid, String galopId) async {}

  @override
  Future<void> envoyerReinitialisation(String email) async {}

  @override
  Future<void> inscrire({
    required String email,
    required String motDePasse,
    required String pseudo,
    required TrancheAge trancheAge,
    required bool consentementParent,
  }) async {}
}

Future<NiveauOffre> offreAvec(ServiceCompte service) async {
  final conteneur = ProviderContainer(overrides: [serviceCompteProvider.overrideWithValue(service)]);
  addTearDown(conteneur.dispose);
  conteneur.listen(offreProvider, (_, __) {});
  await conteneur.read(compteProvider.future);
  await conteneur.read(profilProvider.future);
  return conteneur.read(offreProvider);
}

void main() {
  test('Sans compte : Gratuit', () async {
    expect(await offreAvec(const ServiceCompteAbsent()), NiveauOffre.gratuit);
  });

  test('L’offre vient du profil Firestore', () async {
    expect(await offreAvec(ServiceFaux('premium')), NiveauOffre.premium);
    expect(await offreAvec(ServiceFaux('medium')), NiveauOffre.medium);
  });

  test('Un plan inconnu ne donne jamais un niveau payant', () async {
    expect(await offreAvec(ServiceFaux('platine')), NiveauOffre.gratuit);
  });

  test('Lecture du profil', () {
    final p = ProfilCompte.depuisDocument('u1', {
      'pseudo': 'Kenny',
      'plan': 'medium',
      'planFinLe': '2026-12-30T10:00:00.000Z',
      'trancheAge': 'moins_15',
    });
    expect(p.plan, NiveauOffre.medium);
    expect(p.planFinLe, DateTime.utc(2026, 12, 30, 10));
    expect(p.trancheAge, TrancheAge.moinsDe15);
  });

  test('Le compteur de quiz vient du profil (écrit par le serveur)', () {
    final profil = ProfilCompte.depuisDocument('u1', {
      'plan': 'gratuit',
      'quotas': {
        '2026-12': {'cavalier-1': 1},
      },
    });
    expect(profil.quizUtilises('cavalier-1', DateTime(2026, 12, 15)), 1);
    expect(profil.quizUtilises('cavalier-2', DateTime(2026, 12, 15)), 0);
    expect(profil.quizUtilises('cavalier-1', DateTime(2027, 1, 2)), 0);
    expect(cleMois(DateTime(2026, 3, 1)), '2026-03');
  });

  test('Premium à vie : niveau Premium, même sans abonnement', () {
    final vie = ProfilCompte.depuisDocument('u1', {'plan': 'gratuit', 'vie': true});
    expect(vie.niveau, NiveauOffre.premium);
    final normal = ProfilCompte.depuisDocument('u2', {'plan': 'medium'});
    expect(normal.vie, isFalse);
    expect(normal.niveau, NiveauOffre.medium);
  });
}
