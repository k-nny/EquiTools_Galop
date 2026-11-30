import 'package:equitools_galop/comptes/profil_compte.dart';
import 'package:equitools_galop/comptes/service_compte.dart';
import 'package:equitools_galop/data/donnees_locales.dart';
import 'package:equitools_galop/domain/offre.dart';
import 'package:equitools_galop/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Service de test : un compte connecté dont le serveur renvoie [plan].
class ServiceFaux implements ServiceCompte {
  ServiceFaux(this.plan);

  final String plan;

  @override
  bool get disponible => true;

  @override
  CompteConnecte? get actuel => const CompteConnecte(id: 'u1', email: 'a@b.fr', jeton: 'j');

  @override
  Stream<CompteConnecte?> get changements => const Stream.empty();

  @override
  Stream<void> get recuperationMotDePasse => const Stream.empty();

  @override
  Future<ProfilCompte?> lireProfil() async =>
      ProfilCompte.depuisLigne({'id': 'u1', 'pseudo': 'Kenny', 'plan': plan, 'tranche_age': '15_plus'});

  @override
  Future<void> connecter({required String email, required String motDePasse}) async {}

  @override
  Future<void> changerMotDePasse(String motDePasse) async {}

  @override
  Future<void> deconnecter() async {}

  @override
  Future<void> envoyerReinitialisation(String email) async {}

  @override
  Future<ResultatInscription> inscrire({
    required String email,
    required String motDePasse,
    required String pseudo,
    required TrancheAge trancheAge,
    required bool consentementParent,
  }) async =>
      ResultatInscription.connecte;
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

  test('L’offre vient du profil serveur', () async {
    expect(await offreAvec(ServiceFaux('premium')), NiveauOffre.premium);
    expect(await offreAvec(ServiceFaux('medium')), NiveauOffre.medium);
  });

  test('Un plan inconnu ne donne jamais un niveau payant', () async {
    expect(await offreAvec(ServiceFaux('platine')), NiveauOffre.gratuit);
  });

  test('Lecture du profil', () {
    final p = ProfilCompte.depuisLigne({
      'id': 'u1',
      'pseudo': 'Kenny',
      'plan': 'medium',
      'plan_fin_le': '2026-12-30T10:00:00+00:00',
      'tranche_age': 'moins_15',
    });
    expect(p.plan, NiveauOffre.medium);
    expect(p.planFinLe, DateTime.utc(2026, 12, 30, 10));
    expect(p.trancheAge, TrancheAge.moinsDe15);
  });
}
