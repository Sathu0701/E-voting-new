import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/firebase/firebase_providers.dart';

class AuthDebugPanelPage extends ConsumerWidget {
  const AuthDebugPanelPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(firebaseAuthProvider);
    final user = auth.currentUser;
    final roleState = ref.watch(userRoleAccessStateProvider);
    final providers = (user?.providerData ?? const <UserInfo>[])
        .map((p) => '${p.providerId} (${p.email ?? p.phoneNumber ?? 'n/a'})')
        .join(', ');

    return Scaffold(
      appBar: AppBar(title: const Text('Auth debug panel')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Project: ${Firebase.app().options.projectId}'),
            const SizedBox(height: 8),
            Text('UID: ${user?.uid ?? '(none)'}'),
            const SizedBox(height: 8),
            Text('Role state: ${roleState.status.name}'),
            const SizedBox(height: 8),
            Text('Email: ${user?.email ?? '(none)'}'),
            const SizedBox(height: 8),
            Text('Phone: ${user?.phoneNumber ?? '(none)'}'),
            const SizedBox(height: 8),
            Text('Providers: ${providers.isEmpty ? '(none)' : providers}'),
            if (roleState.message != null) ...[
              const SizedBox(height: 8),
              Text('Role message: ${roleState.message}'),
            ],
            if (roleState.error != null) ...[
              const SizedBox(height: 8),
              Text('Role error: ${roleState.error}'),
            ],
          ],
        ),
      ),
    );
  }
}
