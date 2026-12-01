// Configuration Firebase d'EquiTools Galop.
//
// À REMPLACER par le fichier généré avec la commande :
//   flutterfire configure --project=<projet Firebase EquiTools Galop>
// (un projet dédié : Galop a ses propres comptes et abonnements).
// Le fichier généré garde la même interface : DefaultFirebaseOptions.currentPlatform.
//
// En attendant, la version web se configure à la compilation :
//   --dart-define=FIREBASE_API_KEY=… --dart-define=FIREBASE_APP_ID=…
//   --dart-define=FIREBASE_PROJECT_ID=… --dart-define=FIREBASE_MESSAGING_SENDER_ID=…
//   --dart-define=FIREBASE_AUTH_DOMAIN=…
// Ces valeurs sont publiques (configuration web Firebase), pas des secrets.
// Sans configuration, l'app fonctionne sans compte, en Gratuit.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const _senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const _authDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');

  static FirebaseOptions get currentPlatform {
    if (kIsWeb && _apiKey.isNotEmpty && _appId.isNotEmpty && _projectId.isNotEmpty) {
      return const FirebaseOptions(
        apiKey: _apiKey,
        appId: _appId,
        projectId: _projectId,
        messagingSenderId: _senderId,
        authDomain: _authDomain,
      );
    }
    throw UnsupportedError(
      'Firebase n’est pas configuré : lancer « flutterfire configure » ou passer les --dart-define web.',
    );
  }
}
