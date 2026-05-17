import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/backend_mode.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  if (kDemoMode || !kSupabaseConfigured) {
    throw StateError(
      'Supabase is not configured. Please provide SUPABASE_URL and SUPABASE_ANON_KEY '
      'via --dart-define or run in DEMO_MODE.',
    );
  }
  return Supabase.instance.client;
});


final supabaseAuthProvider = Provider<GoTrueClient>((ref) {
  return ref.watch(supabaseClientProvider).auth;
});
