import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/backend_mode.dart';
import '../demo/demo_auth.dart';
import '../supabase/supabase_providers.dart';
import 'user_profile_providers.dart';
import 'user_role_providers.dart';

class AuthController {
  AuthController(this._ref);

  final Ref _ref;

  /// Aggressively clears any auth-scoped caches so the next
  /// login cannot inherit stale role/verified/profile state.
  void resetAuthScopedState() {
    debugPrint('[AuthController] Invalidate auth-scoped providers');
    _ref.invalidate(userRoleChangesProvider);
    _ref.invalidate(userRoleStreamProvider);
    _ref.invalidate(userVerifiedChangesProvider);
    _ref.invalidate(userVerifiedStreamProvider);
    _ref.invalidate(userProfileChangesProvider);
    _ref.invalidate(userProfileStreamProvider);
    _ref.invalidate(userRoleAccessStateProvider);
  }

  Future<void> signOut() async {
    final uid = kDemoMode
        ? _ref.read(demoAuthUserProvider)?.uid
        : _ref.read(supabaseAuthProvider).currentUser?.id;

    debugPrint('[AuthController] signOut() uid=$uid demo=$kDemoMode');

    if (kDemoMode) {
      await _ref.read(demoAuthControllerProvider.notifier).signOut();
    } else {
      await _ref.read(supabaseAuthProvider).signOut();
    }

    resetAuthScopedState();
  }

  /// Ensures a fresh session by signing out any current user and clearing providers.
  Future<void> prepareForNewLogin() async {
    debugPrint('[AuthController] prepareForNewLogin()');
    if (kDemoMode) {
      if (_ref.read(demoAuthUserProvider) != null) {
        await signOut();
      }
    } else {
      final auth = _ref.read(supabaseAuthProvider);
      if (auth.currentUser != null) {
        await signOut();
      }
    }
    resetAuthScopedState();
  }
}

final authControllerProvider = Provider<AuthController>((ref) {
  return AuthController(ref);
});
