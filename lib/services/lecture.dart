import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Lecture à voix haute des fiches, avec la synthèse vocale du téléphone
/// (ou du navigateur). Aucune donnée n'est envoyée par l'app.
class ServiceLecture {
  ServiceLecture._();
  static final instance = ServiceLecture._();

  final _tts = FlutterTts();
  bool _pret = false;
  final ValueNotifier<bool> enCours = ValueNotifier(false);

  Future<void> _preparer() async {
    if (_pret) return;
    await _tts.setLanguage('fr-FR');
    await _tts.setSpeechRate(kIsWeb ? 0.95 : 0.48);
    _tts.setCompletionHandler(() => enCours.value = false);
    _tts.setCancelHandler(() => enCours.value = false);
    _tts.setErrorHandler((_) => enCours.value = false);
    _pret = true;
  }

  Future<void> lire(String texte) async {
    try {
      await _preparer();
      await _tts.stop();
      enCours.value = true;
      await _tts.speak(texte);
    } catch (erreur) {
      enCours.value = false;
      debugPrint('Lecture impossible : $erreur');
    }
  }

  Future<void> arreter() async {
    enCours.value = false;
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
