import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_providers.dart';
import '../../core/config/backend_mode.dart';

final authStateChangesProvider = StreamProvider<User?>((ref) {
  if (kDemoMode) {
    return const Stream.empty();
  }
  final auth = ref.watch(supabaseAuthProvider);
  return auth.onAuthStateChange.map((state) => state.session?.user);
});
