import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_providers.dart';

final authStateChangesProvider = StreamProvider<User?>((ref) {
  final auth = ref.watch(supabaseAuthProvider);
  
  return auth.onAuthStateChange.map((event) => event.user);
});
