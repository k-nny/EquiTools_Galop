import 'package:flutter/foundation.dart';

/// Configuration des comptes, passée à la compilation :
/// --dart-define=SUPABASE_URL=… --dart-define=SUPABASE_ANON_KEY=…
/// (clé publique « anon », pas la clé de service).
/// Sans elles, l'app fonctionne sans compte, en Gratuit.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

/// Adresse du site (API Stripe, liens des e-mails) pour les apps mobiles.
/// Sur le web, c'est le domaine courant.
const _siteUrl = String.fromEnvironment('SITE_URL');

bool get comptesConfigures => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

/// `null` sur mobile tant que SITE_URL n'est pas fourni.
Uri? get urlSite {
  if (kIsWeb) return Uri.parse(Uri.base.origin);
  return _siteUrl.isEmpty ? null : Uri.parse(_siteUrl);
}

/// Le paiement Stripe n'est proposé que sur le web : dans les apps iOS et
/// Android, un abonnement numérique doit passer par les achats intégrés
/// des stores (règles App Store et Google Play).
bool get paiementWebDisponible => kIsWeb;
