import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

class DemoUser {
  // 'voter' | 'admin'

  const DemoUser({
    required this.uid,
    required this.email,
    required this.role,
    this.displayName,
  });
  final String uid;
  final String email;
  final String? displayName;
  final String role;
}

class DemoAuthState {
  const DemoAuthState({required this.currentUser});

  factory DemoAuthState.signedOut() => const DemoAuthState(currentUser: null);
  final DemoUser? currentUser;
}

typedef _UserRecord = ({String password, DemoUser user});

class DemoAuthController extends StateNotifier<DemoAuthState> {
  DemoAuthController() : super(DemoAuthState.signedOut()) {
    // Seed a default demo user for review.
    _users['test@example.com'] = (
      password: 'password123',
      user: const DemoUser(
        uid: 'demo-uid-1',
        email: 'test@example.com',
        role: 'voter',
        displayName: 'Test User',
      ),
    );

    // Seed a demo admin for admin panel review.
    _users['admin@gmail.com'] = (
      password: 'admin123',
      user: const DemoUser(
        uid: 'demo-admin-uid-1',
        email: 'admin@gmail.com',
        role: 'admin',
        displayName: 'Admin User',
      ),
    );
    _emit();
  }

  final _authChanges = StreamController<DemoUser?>.broadcast();
  Stream<DemoUser?> authStateChanges() => _authChanges.stream;

  final Map<String, _UserRecord> _users = {};

  DemoUser? get currentUser => state.currentUser;

  Future<void> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final key = email.trim().toLowerCase();
    final rec = _users[key];
    if (rec == null) {
      throw DemoAuthException(
        'user-not-found',
        'No user found for that email.',
      );
    }
    if (rec.password != password) {
      throw DemoAuthException('wrong-password', 'Wrong password provided.');
    }

    state = DemoAuthState(currentUser: rec.user);
    _emit();
  }

  Future<DemoUser> createUserWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final key = email.trim().toLowerCase();
    if (key.isEmpty) {
      throw DemoAuthException('invalid-email', 'Email is required.');
    }
    if (_users.containsKey(key)) {
      throw DemoAuthException(
        'email-already-in-use',
        'An account already exists with that email address.',
      );
    }
    if (password.length < 6) {
      throw DemoAuthException(
        'weak-password',
        'Password should be at least 6 characters.',
      );
    }

    final user = DemoUser(
      uid: 'demo-uid-${_users.length + 1}',
      email: key,
      role: 'voter',
      displayName: (displayName == null || displayName.trim().isEmpty)
          ? null
          : displayName.trim(),
    );

    _users[key] = (password: password, user: user);
    state = DemoAuthState(currentUser: user);
    _emit();
    return user;
  }

  Future<void> signOut() async {
    state = DemoAuthState.signedOut();
    _emit();
  }

  void _emit() {
    _authChanges.add(state.currentUser);
  }

  @override
  void dispose() {
    _authChanges.close();
    super.dispose();
  }
}

class DemoAuthException implements Exception {
  DemoAuthException(this.code, this.message);
  final String code;
  final String message;

  @override
  String toString() => message;
}

final demoAuthControllerProvider =
    StateNotifierProvider<DemoAuthController, DemoAuthState>((ref) {
      return DemoAuthController();
    });

final demoAuthUserProvider = Provider<DemoUser?>((ref) {
  return ref.watch(demoAuthControllerProvider).currentUser;
});

final demoAuthStateChangesProvider = Provider<Stream<DemoUser?>>((ref) {
  return ref.read(demoAuthControllerProvider.notifier).authStateChanges();
});
