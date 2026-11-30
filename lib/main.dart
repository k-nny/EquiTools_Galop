import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'comptes/config.dart';
import 'comptes/service_compte.dart';
import 'data/depot_local.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();

  ServiceCompte service = const ServiceCompteAbsent();
  if (comptesConfigures) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
    service = ServiceCompteSupabase(Supabase.instance.client);
  }

  runApp(
    ProviderScope(
      overrides: [
        depotLocalProvider.overrideWithValue(DepotLocal(StockagePreferences(preferences))),
        serviceCompteProvider.overrideWithValue(service),
      ],
      child: const EquiToolsGalopApp(),
    ),
  );
}
