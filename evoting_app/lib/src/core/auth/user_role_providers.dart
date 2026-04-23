import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/backend_mode.dart';
import '../demo/demo_auth.dart';
import '../supabase/supabase_providers.dart';

/// App role as stored in `users/{id}.role`.
///
/// Valid values: `admin` | `voter`.
enum UserRole { admin, voter, unknown }

class AppRoles {
  static const admin = 'admin';
  static const voter = 'voter';
}

enum UserRoleAccessStatus { loading, admin, voter, error }

class UserRoleAccessState {
  const UserRoleAccessState._({
    required this.status,
    this.role,
    this.message,
    this.error,
  });

  const UserRoleAccessState.loading()
    : this._(
        status: UserRoleAccessStatus.loading,
        role: null,
        message: null,
        error: null,
      );

  const UserRoleAccessState.admin()
    : this._(
        status: UserRoleAccessStatus.admin,
        role: UserRole.admin,
        message: null,
        error: null,
      );

  const UserRoleAccessState.voter()
    : this._(
        status: UserRoleAccessStatus.voter,
        role: UserRole.voter,
        message: null,
        error: null,
      );

  const UserRoleAccessState.error({String? message, Object? error})
    : this._(
        status: UserRoleAccessStatus.error,
        role: null,
        message: message,
        error: error,
      );

  final UserRoleAccessStatus status;
  final UserRole? role;
  final String? message;
  final Object? error;
}

extension UserRoleX on UserRole {
  static UserRole fromFirestoreValue(Object? raw) {
    final v = raw is String ? raw.trim().toLowerCase() : null;
    switch (v) {
      case AppRoles.admin:
        return UserRole.admin;
      case AppRoles.voter:
        return UserRole.voter;
      default:
        return UserRole.unknown;
    }
  }

  String? get firestoreValue {
    return switch (this) {
      UserRole.admin => AppRoles.admin,
      UserRole.voter => AppRoles.voter,
      UserRole.unknown => null,
    };
  }
}

/// Emits the current user's role whenever it changes.
final userRoleChangesProvider = Provider.autoDispose<Stream<UserRole?>>((ref) {
  if (kDemoMode) {
    Stream<UserRole?> stream() async* {
      yield UserRoleX.fromFirestoreValue(ref.read(demoAuthUserProvider)?.role);
      yield* ref
          .read(demoAuthStateChangesProvider)
          .map((u) => UserRoleX.fromFirestoreValue(u?.role));
    }

    return stream().distinct();
  }

  final client = ref.read(supabaseClientProvider);
  final auth = ref.read(supabaseAuthProvider);

  Stream<UserRole?> roleStreamForUser(String uid) async* {
    // Initial fetch
    try {
      final res = await client
          .from('profiles')
          .select('role')
          .eq('id', uid)
          .maybeSingle();
      
      if (res == null) {
        yield UserRole.unknown;
      } else {
        yield UserRoleX.fromFirestoreValue(res['role']);
      }
    } catch (e) {
      debugPrint('[UserRole] Error fetching role for $uid: $e');
      yield UserRole.unknown;
    }

    // Stream updates
    yield* client
        .from('profiles')
        .stream(primaryKey: ['id'])
        .eq('id', uid)
        .map((data) {
          if (data.isEmpty) return UserRole.unknown;
          return UserRoleX.fromFirestoreValue(data.first['role']);
        });
  }

  Stream<UserRole?> stream() async* {
    await for (final state in auth.onAuthStateChange) {
      final user = state.user;
      if (user == null) {
        yield null;
        continue;
      }

      yield null; // Emit reset
      yield* roleStreamForUser(user.id);
    }
  }

  return stream().asBroadcastStream();
});

final userRoleStreamProvider = StreamProvider<UserRole?>((ref) {
  return ref.watch(userRoleChangesProvider);
});

/// Emits whether the current user is verified.
final userVerifiedChangesProvider = Provider.autoDispose<Stream<bool?>>((ref) {
  if (kDemoMode) {
    Stream<bool?> stream() async* {
      yield true;
      yield* ref.read(demoAuthStateChangesProvider).map((_) => true);
    }

    return stream().distinct();
  }

  final client = ref.read(supabaseClientProvider);
  final auth = ref.read(supabaseAuthProvider);

  Stream<bool?> verifiedStreamForUser(String uid) async* {
    try {
      final res = await client
          .from('profiles')
          .select('is_verified')
          .eq('id', uid)
          .maybeSingle();
      yield (res?['is_verified'] as bool?) ?? false;
    } catch (_) {
      yield false;
    }

    yield* client
        .from('profiles')
        .stream(primaryKey: ['id'])
        .eq('id', uid)
        .map((data) {
          if (data.isEmpty) return false;
          return (data.first['is_verified'] as bool?) ?? false;
        });
  }

  final stream = auth.onAuthStateChange.asyncExpand((state) {
    final user = state.user;
    if (user == null) return Stream.value(null);
    return verifiedStreamForUser(user.id);
  }).distinct();

  return stream.asBroadcastStream();
});

final userVerifiedStreamProvider = StreamProvider<bool?>((ref) {
  return ref.watch(userVerifiedChangesProvider);
});

final userRoleAccessStateProvider = Provider<UserRoleAccessState>((ref) {
  if (kDemoMode) {
    final demoUser = ref.watch(demoAuthUserProvider);
    if (demoUser == null) return const UserRoleAccessState.loading();

    final demoRole = UserRoleX.fromFirestoreValue(demoUser.role);
    return switch (demoRole) {
      UserRole.admin => const UserRoleAccessState.admin(),
      UserRole.voter => const UserRoleAccessState.voter(),
      UserRole.unknown => const UserRoleAccessState.error(
        message: 'Demo: Role is missing or invalid.',
      ),
    };
  }

  final roleAsync = ref.watch(userRoleStreamProvider);
  
  return roleAsync.when(
    data: (role) {
      if (role == null) return const UserRoleAccessState.loading();
      if (role == UserRole.admin) return const UserRoleAccessState.admin();
      if (role == UserRole.voter) return const UserRoleAccessState.voter();
      
      return const UserRoleAccessState.error(
        message: 'Role is missing or invalid in Supabase profiles.',
      );
    },
    loading: () => const UserRoleAccessState.loading(),
    error: (err, stack) => UserRoleAccessState.error(
      message: 'Unable to load your role from profiles.',
      error: err,
    ),
  );
});

final authStateChangesProvider = StreamProvider<User?>((ref) {
  return ref.watch(supabaseAuthProvider).onAuthStateChange.map((event) => event.user);
});
