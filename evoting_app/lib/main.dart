import 'package:flutter/material.dart';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'src/app/evoting_app.dart';
import 'src/core/config/backend_mode.dart';
import 'src/core/services/india_regions_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('GLOBAL_ERROR: ${details.exception}');
    debugPrint('STACKTRACE: ${details.stack}');
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('PLATFORM_ERROR: $error');
    debugPrint('STACKTRACE: $stack');
    return true;
  };

  debugPrint(
    'EVotingApp starting. DEMO_MODE=$kDemoMode platform=$defaultTargetPlatform isWeb=$kIsWeb',
  );
  if (kDemoMode) {
    debugPrint('WARNING: App running in DEMO MODE, Firestore roles ignored');
  }

  if (!kDemoMode) {
    const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      debugPrint('WARNING: Supabase URL or Anon Key is missing.');
      debugPrint('Please run with: --dart-define=SUPABASE_URL=YOUR_URL --dart-define=SUPABASE_ANON_KEY=YOUR_KEY');
    } else {
      await Supabase.initialize(
        url: supabaseUrl,
        anonKey: supabaseAnonKey,
      );
      debugPrint('Supabase initialized.');
    }
  }

  await IndiaRegionsService.load();
  runApp(const ProviderScope(child: EVotingApp()));
}
