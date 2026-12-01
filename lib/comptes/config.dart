import 'package:flutter/foundation.dart';

/// Adresse du site (API Stripe) pour les apps mobiles :
/// --dart-define=SITE_URL=https://… . Sur le web, c'est le domaine courant.
const _siteUrl = String.fromEnvironment('SITE_URL');

/// `null` sur mobile tant que SITE_URL n'est pas fourni.
Uri? get urlSite {
  if (kIsWeb) return Uri.parse(Uri.base.origin);
  return _siteUrl.isEmpty ? null : Uri.parse(_siteUrl);
}

/// Le paiement Stripe n'est proposé que sur le web : dans les apps iOS et
/// Android, un abonnement numérique doit passer par les achats intégrés
/// des stores (règles App Store et Google Play).
bool get paiementWebDisponible => kIsWeb;
