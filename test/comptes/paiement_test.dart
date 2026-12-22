import 'dart:convert';

import 'package:equitools_galop/admin/diagnostic_paiement.dart';
import 'package:equitools_galop/admin/service_admin.dart';
import 'package:equitools_galop/comptes/api_abonnement.dart';
import 'package:equitools_galop/comptes/profil_compte.dart';
import 'package:equitools_galop/data/depot_local.dart';
import 'package:equitools_galop/features/compte/compte_ecran.dart';
import 'package:equitools_galop/features/compte/retours_ecran.dart';
import 'package:equitools_galop/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'offre_compte_test.dart' show ServiceFaux;

final maintenant = DateTime(2026, 12, 22, 10);

ProfilCompte profil([Map<String, dynamic> champs = const {}]) =>
    ProfilCompte.depuisDocument('u1', {'pseudo': 'Kenny', 'plan': 'gratuit', ...champs});

http.Response json(Object corps, [int code = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(corps)), code, headers: {'content-type': 'application/json; charset=utf-8'});

/// L'app réduite à [ecran], avec un compte dont le profil est [p].
Widget appli(Widget ecran, ProfilCompte p, MockClient client, {Uri? adresse}) {
  final messager = GlobalKey<ScaffoldMessengerState>();
  final base = Uri.parse('https://galop.example');
  return ProviderScope(
    overrides: [
      depotLocalProvider.overrideWithValue(DepotLocal(StockageMemoire())),
      horlogeProvider.overrideWithValue(() => maintenant),
      serviceCompteProvider.overrideWithValue(ServiceFaux('gratuit')),
      profilProvider.overrideWith((ref) => Stream.value(p)),
      apiAbonnementProvider.overrideWithValue(ApiAbonnement(client: client, base: base)),
      serviceAdminProvider.overrideWithValue(ServiceAdmin(() async => 'jeton', client: client, base: base)),
      estAdminProvider.overrideWith((ref) async => false),
    ],
    child: MaterialApp(
      scaffoldMessengerKey: messager,
      home: Retours(messager: messager, adresse: adresse ?? base, child: ecran),
    ),
  );
}

void main() {
  test('Offre à vérifier : période passée ou paiement refusé, jamais un Premium à vie', () {
    expect(profil().offreAVerifier(maintenant), isFalse);
    expect(profil({'plan': 'premium', 'planFinLe': '2026-12-21T10:00:00Z'}).offreAVerifier(maintenant), isTrue);
    expect(profil({'plan': 'premium', 'planFinLe': '2027-12-21T10:00:00Z'}).offreAVerifier(maintenant), isFalse);
    expect(profil({'planImpaye': true}).offreAVerifier(maintenant), isTrue);
    expect(profil({'planImpaye': true, 'vie': true}).offreAVerifier(maintenant), isFalse);
  });

  group('Retour du paiement', () {
    const page = Scaffold(body: Text('Accueil'));
    final retour = Uri.parse('https://galop.example/?paiement=ok');

    testWidgets('relit jusqu’à voir l’offre active, puis s’arrête', (tester) async {
      var appels = 0;
      final client = MockClient((r) async {
        expect(r.url.path, '/api/synchroniser');
        appels++;
        return json({'plan': appels < 3 ? 'gratuit' : 'premium'});
      });
      await tester.pumpWidget(appli(page, profil(), client, adresse: retour));
      await tester.pump();
      expect(find.textContaining('Paiement reçu'), findsOneWidget);
      for (final attente in attentesRetourPaiement) {
        await tester.pump(attente);
        await tester.pump();
      }
      await tester.pump(const Duration(seconds: 1));
      expect(appels, 3);
      await tester.pumpAndSettle();
    });

    testWidgets('annonce l’offre active', (tester) async {
      final client = MockClient((_) async => json({'plan': 'medium'}));
      await tester.pumpWidget(appli(page, profil(), client, adresse: retour));
      await tester.pump(attentesRetourPaiement.first);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Ton offre Medium est active.'), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('prix inconnu : prévient et n’insiste pas', (tester) async {
      var appels = 0;
      final client = MockClient((_) async {
        appels++;
        return json({'erreur': 'prix_inconnu'}, 409);
      });
      await tester.pumpWidget(appli(page, profil(), client, adresse: retour));
      for (final attente in attentesRetourPaiement) {
        await tester.pump(attente);
        await tester.pump();
      }
      expect(appels, 1);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('À l’ouverture, une période passée est relue une seule fois', (tester) async {
    var appels = 0;
    final client = MockClient((_) async {
      appels++;
      return json({'plan': 'gratuit'});
    });
    final p = profil({'plan': 'premium', 'planFinLe': '2026-12-01T10:00:00Z'});
    await tester.pumpWidget(appli(const SizedBox(), p, client));
    await tester.pumpAndSettle();
    expect(appels, 1);
  });

  group('Mon compte', () {
    final client = MockClient((_) async => json({'plan': 'gratuit'}));

    testWidgets('paiement refusé : explique et propose de régler, pas de racheter', (tester) async {
      await tester.pumpWidget(appli(const CompteEcran(), profil({'planImpaye': true}), client));
      await tester.pumpAndSettle();
      expect(find.textContaining('paiement a été refusé'), findsOneWidget);
      expect(find.text('Gérer ou résilier mon abonnement'), findsOneWidget);
      expect(find.text('Voir les offres'), findsNothing);
    });

    testWidgets('résilié : la date de fin, et plus de bouton Résilier', (tester) async {
      final p = profil({'plan': 'premium', 'planFinLe': '2027-03-05T12:00:00Z', 'planResilie': true});
      await tester.pumpWidget(appli(const CompteEcran(), p, client));
      await tester.pumpAndSettle();
      expect(find.textContaining('reste active jusqu’au 05/03/2027'), findsOneWidget);
      expect(find.text('Résilier mon abonnement'), findsNothing);
      expect(find.text('Gérer mon abonnement'), findsOneWidget);
    });
  });

  testWidgets('Diagnostic : affiche ce qui est à corriger', (tester) async {
    final client = MockClient((r) async {
      expect(jsonDecode(r.body), {'action': 'diagnosticPaiement'});
      return json({
        'points': [
          {'etat': 'ok', 'titre': 'Clé Stripe', 'detail': 'Mode test'},
          {'etat': 'erreur', 'titre': 'Secret du webhook', 'detail': 'À remplir'},
        ],
      });
    });
    await tester.pumpWidget(appli(const Scaffold(body: SingleChildScrollView(child: DiagnosticPaiement())), profil(), client));
    await tester.tap(find.text('Vérifier le paiement'));
    await tester.pumpAndSettle();
    expect(find.text('Mode test'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('À corriger')), findsOneWidget);
  });
}
