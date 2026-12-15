import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/statut_contenu.dart';
import '../state/providers.dart';

/// Statuts de relecture enregistrés par l'administration
/// (statuts_contenu/{galopId}, lecture publique). Une erreur (règles pas
/// encore publiées, pas de réseau) revient à « aucun statut en ligne » :
/// l'app garde alors ceux des fichiers.
class SourceStatutsFirebase implements SourceStatuts {
  SourceStatutsFirebase({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<Map<String, StatutContenu>> statuts(String galopId) => _firestore
      .collection('statuts_contenu')
      .doc(galopId)
      .snapshots()
      .map((s) => lireStatuts(s.data()))
      .handleError((Object _) {});

  @override
  Stream<Map<String, Map<String, dynamic>>> corrections(String galopId) => _firestore
      .collection('corrections_contenu')
      .doc(galopId)
      .snapshots()
      .map((s) => lireCorrections(s.data()))
      .handleError((Object _) {});
}

/// Lecture tolérante du document de corrections : seules les entrées qui
/// sont des objets sont gardées.
Map<String, Map<String, dynamic>> lireCorrections(Map<String, dynamic>? donnees) => {
      for (final e in (donnees ?? const <String, dynamic>{}).entries)
        if (e.value is Map) e.key: Map<String, dynamic>.from(e.value as Map),
    };

/// Lecture tolérante d'un document de statuts : les valeurs inconnues sont
/// ignorées.
Map<String, StatutContenu> lireStatuts(Map<String, dynamic>? donnees) {
  final statuts = <String, StatutContenu>{};
  for (final e in (donnees ?? const <String, dynamic>{}).entries) {
    for (final s in StatutContenu.values) {
      if (s.code == e.value) statuts[e.key] = s;
    }
  }
  return statuts;
}
