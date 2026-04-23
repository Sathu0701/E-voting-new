import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/auth/user_role_providers.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/supabase/supabase_providers.dart';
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
                            'Hello, ${fbUser.email ?? fbUser.id}',
                          ),
                          const SizedBox(height: 12),
                          Text(
                            access.message ??
                                'Unable to determine your role from Supabase.',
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
                        fbUser.email ?? fbUser.id;
                    final verifiedAsync = ref.watch(userVerifiedStreamProvider);
                    final verifiedFromProvider = verifiedAsync.valueOrNull;

                    final client = ref.read(supabaseClientProvider);
                    return StreamBuilder<List<Map<String, dynamic>>>(
                      stream: client
                          .from('profiles')
                          .stream(primaryKey: ['id'])
                          .eq('id', fbUser.id),
                      builder: (context, snap) {
                        if (snap.hasError) {
                          return ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text('Hello, $displayName'),
                              const SizedBox(height: 12),
                              const Text(
                                'Cannot read your profile from Supabase.',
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

                        if (snap.data!.isEmpty) {
                          return ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text('Hello, $displayName'),
                              const SizedBox(height: 12),
                              const Text(
                                'Your voter profile is not complete yet. Please finish voter registration.',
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

                        final data = snap.data!.first;
                        final roleEnum = UserRoleX.fromFirestoreValue(
                          data['role'],
                        );
                        final role = roleEnum.firestoreValue ?? 'unknown';

                        if (roleEnum == UserRole.unknown) {
                          return ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text('Hello, $displayName'),
                              const SizedBox(height: 12),
                              const Text(
                                'Role missing/invalid in Supabase profiles.',
                              ),
                            ],
                          );
                        }

                        final verified =
                            verifiedFromProvider ??
                            ((data['is_verified'] as bool?) ?? false);
                        final district = (data['district_id'] as String?)?.trim(); // Use district_id or fetch name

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
                              Text('District ID: $district'),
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
                                'Your account is pending verification by the admin.',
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
