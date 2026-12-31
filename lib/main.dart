import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final name in ['BarlowCondensed', 'PlayfairDisplay', 'Caveat']) {
      final license = await rootBundle.loadString('assets/fonts/$name-OFL.txt');
      yield LicenseEntryWithLineBreaks([name], license);
    }
  });
  if (SupabaseConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        anonKey: SupabaseConfig.anonKey,
      );
      SupabaseConfig.markInitialized(value: true);
    } catch (error) {
      debugPrint('Supabase initialization failed; using local mode: $error');
      SupabaseConfig.markInitialized(value: false);
    }
  }
  runApp(const NexoraApp());
}
