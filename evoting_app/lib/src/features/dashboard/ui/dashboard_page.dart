import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/auth/user_role_providers.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../auth/auth_providers.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demoUser = ref.watch(demoAuthUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            onPressed: () async {
              await ref.read(authControllerProvider).signOut();

              if (context.mounted) context.go('/auth');
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: kDemoMode
            ? (demoUser == null
                  ? const Center(child: Text('Not signed in'))
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text('Hello, ${demoUser.email}'),
                        const SizedBox(height: 8),
                        Text('Role: ${demoUser.role}'),
                        const SizedBox(height: 16),
                        if (demoUser.role == 'admin')
                          ListTile(
                            title: const Text('Admin panel'),
                            subtitle: const Text(
                              'Create and manage elections/candidates',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push('/admin'),
                          )
                        else
                          ListTile(
                            title: const Text('Active elections'),
                            subtitle: const Text('Vote and view results'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push('/elections'),
                          ),
                      ],
                    ))
            : Builder(
                builder: (context) {
                  final authAsync = ref.watch(authStateChangesProvider);
                  final fbUser = authAsync.valueOrNull;
                  if (authAsync.isLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (authAsync.hasError) {
                    return Center(
                      child: Text('Auth error: ${authAsync.error}'),
                    );
                  }
                  if (fbUser == null) {
                    return const Center(child: Text('Not signed in'));
                  }

                  return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    stream: ref
                        .read(firestoreProvider)
                        .doc('users/${fbUser.uid}')
                        .snapshots(),
                    builder: (context, snap) {
                      if (snap.hasError) {
                        return ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text('Hello, ${fbUser.email ?? fbUser.uid}'),
                            const SizedBox(height: 12),
                            const Text(
                              'Cannot read your profile from Firestore (permission denied).\n'
                              'Deploy the included Firestore rules and ensure signed-in users can read `users/{uid}`.',
                            ),
                            const SizedBox(height: 12),
                            Text('Error: ${snap.error}'),
                            const SizedBox(height: 16),
                            ListTile(
                              title: const Text('Elections'),
                              subtitle: const Text('Open elections list'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.push('/elections'),
                            ),
                          ],
                        );
                      }

                      if (!snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (!snap.data!.exists) {
                        return ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text('Hello, ${fbUser.email ?? fbUser.uid}'),
                            const SizedBox(height: 12),
                            const Text(
                              'Your profile document is missing (users/{uid}).\n\n'
                              'Fix: sign out and sign in again, or have an operator create users/{uid} with role.',
                            ),
                          ],
                        );
                      }

                      final data = snap.data!.data();
                      final roleEnum = UserRoleX.fromFirestoreValue(
                        data?['role'],
                      );
                      final roleText = roleEnum.firestoreValue ?? 'unknown';

                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text('Hello, ${fbUser.email ?? fbUser.uid}'),
                          const SizedBox(height: 8),
                          Text('Role: $roleText'),
                          const SizedBox(height: 16),
                          if (roleEnum == UserRole.admin)
                            ListTile(
                              title: const Text('Admin panel'),
                              subtitle: const Text(
                                'Create and manage elections/candidates',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.push('/admin'),
                            )
                          else if (roleEnum == UserRole.voter)
                            ListTile(
                              title: const Text('Active elections'),
                              subtitle: const Text('Vote and view results'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.push('/elections'),
                            ),
                          if (roleEnum == UserRole.unknown)
                            const Padding(
                              padding: EdgeInsets.only(top: 12),
                              child: Text(
                                'Your role is missing/invalid. Ask an admin/operator to set users/{uid}.role to "admin" or "voter".',
                                textAlign: TextAlign.center,
                              ),
                            ),
                        ],
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}
