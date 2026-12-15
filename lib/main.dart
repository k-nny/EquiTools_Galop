import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'comptes/service_compte.dart';
import 'comptes/statuts_firebase.dart';
import 'data/depot_local.dart';
import 'firebase_options.dart';
import 'state/providers.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // Web : Flutter dessine dans un canvas. L'arbre d'accessibilité rend les
  // boutons visibles aux lecteurs d'écran (et aux outils de test).
  if (kIsWeb) binding.ensureSemantics();
  final preferences = await SharedPreferences.getInstance();

  // Comptes EquiTools Galop (Firebase) si la configuration est présente ;
  // sinon l'app reste utilisable sans compte, en Gratuit.
  ServiceCompte service = const ServiceCompteAbsent();
  SourceStatuts statuts = const SourceStatutsAbsente();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    service = ServiceCompteFirebase();
    statuts = SourceStatutsFirebase();
  } catch (erreur) {
    debugPrint('Comptes désactivés : $erreur');
  }

  runApp(
    ProviderScope(
      overrides: [
        depotLocalProvider.overrideWithValue(DepotLocal(StockagePreferences(preferences))),
        serviceCompteProvider.overrideWithValue(service),
        sourceStatutsProvider.overrideWithValue(statuts),
      ],
      child: const EquiToolsGalopApp(),
    ),
  );
}
