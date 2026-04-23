import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/auth/user_role_providers.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/widgets/themed_image_background.dart';
import '../../auth/auth_providers.dart';

class VoterPage extends ConsumerWidget {
  const VoterPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demoUser = ref.watch(demoAuthUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Voter'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.go('/'),
          icon: const Icon(Icons.arrow_back),
        ),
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
      body: ThemedImageBackground(
        imageAssetPath: 'assets/images/vote_box.png',
        overlayColor: Colors.white.withValues(alpha: 0.70),
        blurSigma: 1.5,
        child: SafeArea(
          child: kDemoMode
              ? (demoUser == null
                    ? const Center(child: Text('Not signed in'))
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text('Hello, ${demoUser.email}'),
                          const SizedBox(height: 16),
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

                    final access = ref.watch(userRoleAccessStateProvider);
                    if (access.status == UserRoleAccessStatus.loading) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (access.status == UserRoleAccessStatus.error) {
                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text(
                            'Hello, ${fbUser.phoneNumber ?? fbUser.email ?? fbUser.uid}',
                          ),
                          const SizedBox(height: 12),
                          Text(
                            access.message ??
                                'Unable to determine your role from Firestore.',
                          ),
                          if (access.error != null) ...[
                            const SizedBox(height: 8),
                            Text('Error: ${access.error}'),
                          ],
                        ],
                      );
                    }

                    if (access.status == UserRoleAccessStatus.admin) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (context.mounted) context.go('/admin');
                      });
                      return const Center(child: CircularProgressIndicator());
                    }

                    final displayName =
                        fbUser.phoneNumber ?? fbUser.email ?? fbUser.uid;
                    final verifiedAsync = ref.watch(userVerifiedStreamProvider);
                    final verifiedFromProvider = verifiedAsync.valueOrNull;

                    return StreamBuilder<
                      DocumentSnapshot<Map<String, dynamic>>
                    >(
                      stream: ref
                          .read(firestoreProvider)
                          .doc('users/${fbUser.uid}')
                          .snapshots(),
                      builder: (context, snap) {
                        if (snap.hasError) {
                          return ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text('Hello, $displayName'),
                              const SizedBox(height: 12),
                              const Text(
                                'Cannot read your profile from Firestore (permission denied).\n'
                                'Deploy the included Firestore rules and ensure signed-in users can read `users/{uid}`.',
                              ),
                              const SizedBox(height: 12),
                              Text('Error: ${snap.error}'),
                              const SizedBox(height: 16),
                              ListTile(
                                title: const Text('Active elections'),
                                subtitle: const Text('Vote and view results'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: null,
                              ),
                            ],
                          );
                        }

                        if (!snap.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        if (!snap.data!.exists) {
                          return ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text('Hello, $displayName'),
                              const SizedBox(height: 12),
                              const Text(
                                'Your voter profile is not complete yet. Please finish voter registration to add your district and verification status.',
                              ),
                              const SizedBox(height: 16),
                              FilledButton(
                                onPressed: () =>
                                    context.push('/voter-register'),
                                child: const Text(
                                  'Complete voter registration',
                                ),
                              ),
                            ],
                          );
                        }

                        final data = snap.data!.data();
                        final roleEnum = UserRoleX.fromFirestoreValue(
                          data?['role'],
                        );
                        final role = roleEnum.firestoreValue ?? 'unknown';

                        if (roleEnum == UserRole.unknown) {
                          return ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text('Hello, $displayName'),
                              const SizedBox(height: 12),
                              const Text(
                                'Role missing/invalid in users/{uid}.role. Routing is blocked until fixed by admin.',
                              ),
                            ],
                          );
                        }

                        final verified =
                            verifiedFromProvider ??
                            ((data?['verified'] as bool?) ?? false);
                        final district = (data?['district'] as String?)?.trim();

                        final statusText = verified
                            ? 'Verified'
                            : 'Not verified';

                        final electionsTile = ListTile(
                          title: const Text('Active elections'),
                          subtitle: const Text('Vote and view results'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/elections'),
                        );

                        return ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text('Hello, $displayName'),
                            const SizedBox(height: 8),
                            Text('Role: $role'),
                            if (district != null && district.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text('District: $district'),
                            ],
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(
                                  verified
                                      ? Icons.verified
                                      : Icons.pending_outlined,
                                  color: verified ? Colors.green : null,
                                ),
                                const SizedBox(width: 8),
                                Text(statusText),
                              ],
                            ),
                            if (!verified) ...[
                              const SizedBox(height: 12),
                              const Text(
                                'Your account is pending verification by the admin.\n'
                                'You can still browse elections; voting may be restricted by backend rules.',
                              ),
                            ],
                            const SizedBox(height: 16),
                            electionsTile,
                          ],
                        );
                      },
                    );
                  },
                ),
        ),
      ),
    );
  }
}
