import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/storage/preferences.dart';
import 'core/config/environment.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  debugPrint('[SMARTDTM_BOOT] environment=${activeEnvironment.name}');
  debugPrint('[SMARTDTM_BOOT] catalog_source=youtube');
  debugPrint('[SMARTDTM_BOOT] iptv_enabled=false');
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const ChbpApp(),
    ),
  );
}
