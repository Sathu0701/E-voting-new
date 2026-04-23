import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/widgets/error_panel.dart';
import '../../../core/widgets/loading_with_hint.dart';
import '../services/admin_providers.dart';
import 'admin_background.dart';

class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(userRoleAccessStateProvider);

    if (access.status == UserRoleAccessStatus.loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin')),
        body: const AdminBackground(
          child: SafeArea(
            child: LoadingWithHint(
              label: 'Loading your admin role…',
              hint:
                  'If this keeps loading, check internet connection and Firestore rules for users/{uid}.',
            ),
          ),
        ),
      );
    }

    if (access.status == UserRoleAccessStatus.error) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin')),
        body: AdminBackground(
          child: SafeArea(
            child: ErrorPanel(
              error: access.error ?? StateError(access.message ?? 'Role error'),
              title: 'Cannot determine your role',
              hint:
                  access.message ??
                  'This is usually caused by missing/insufficient Firestore rules for users/{uid}.',
            ),
          ),
        ),
      );
    }

    if (access.status != UserRoleAccessStatus.admin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/home');
      });
      return const Scaffold(
        body: SafeArea(child: Center(child: CircularProgressIndicator())),
      );
    }

    final electionsAsync = ref.watch(adminElectionsProvider);
    final uid = ref.read(firebaseAuthProvider).currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin'),
        actions: [
          IconButton(
            tooltip: 'Verify voters',
            onPressed: () => context.push('/admin/voters'),
            icon: const Icon(Icons.verified_user_outlined),
          ),
          IconButton(
            tooltip: 'Create election',
            onPressed: () => context.push('/admin/create-election'),
            icon: const Icon(Icons.add),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: () async {
              await ref.read(authControllerProvider).signOut();
              if (context.mounted) context.go('/auth');
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/admin/create-election'),
        icon: const Icon(Icons.add),
        label: const Text('Create election'),
      ),
      body: AdminBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: electionsAsync.when(
                loading: () => const LoadingWithHint(
                  label: 'Loading elections…',
                  hint:
                      'If this keeps loading, check your internet connection and Firestore rules for elections.',
                ),
                error: (e, _) {
                  final isDenied =
                      e is FirebaseException &&
                      e.plugin == 'cloud_firestore' &&
                      e.code == 'permission-denied';
                  final hint = isDenied
                      ? 'Firestore denied access to elections. This usually means this account is NOT admin on the server.\n'
                            'Fix: set users/{uid}.role = "admin" (or run: node firebase/scripts/promote-admin.js --uid <UID>).'
                            '${uid == null ? '' : '\n\nUID: $uid'}'
                      : 'Likely causes: offline network, Firestore permission-denied, or missing indexes.';

                  return ErrorPanel(
                    error: e,
                    title: 'Cannot load elections',
                    hint: hint,
                  );
                },
                data: (elections) {
                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: elections.length + 1,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        // Stats dashboard
                        final votersAsync = ref.watch(adminTotalVotersProvider);
                        final votesAsync = ref.watch(adminTotalVotesProvider);
                        final activeAsync = ref.watch(
                          adminActiveElectionsCountProvider,
                        );

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Dashboard',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    if (elections.isNotEmpty) ...[
                                      FilledButton.tonal(
                                        onPressed: () =>
                                            context.push('/admin/results'),
                                        child: const Text('View Results'),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 16),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final width = constraints.maxWidth;
                                    // 3-up looks good on tablets; 2-up prevents
                                    // cramped vertical space on smaller phones.
                                    final crossAxisCount = width < 420 ? 2 : 3;

                                    return GridView.count(
                                      crossAxisCount: crossAxisCount,
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      mainAxisSpacing: 8,
                                      crossAxisSpacing: 8,
                                      childAspectRatio: width < 420
                                          ? 1.15
                                          : 0.95,
                                      children: [
                                        _StatCard(
                                          label: 'Voters',
                                          valueAsync: votersAsync,
                                          icon: Icons.people,
                                        ),
                                        _StatCard(
                                          label: 'Votes Cast',
                                          valueAsync: votesAsync,
                                          icon: Icons.how_to_vote,
                                        ),
                                        _StatCard(
                                          label: 'Active',
                                          valueAsync: activeAsync,
                                          icon: Icons.event_available,
                                        ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  elections.isEmpty
                                      ? 'No elections yet. Create one to get started.'
                                      : 'Elections listed below',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final e = elections[i - 1];
                      final dates = (e.startDate != null && e.endDate != null)
                          ? '${_fmtDate(e.startDate!)} → ${_fmtDate(e.endDate!)}'
                          : null;
                      final lines = <String?>[
                        'District: ${e.district.trim()}',
                        if (dates != null) 'Time: $dates',
                        (e.description?.isNotEmpty ?? false)
                            ? e.description
                            : null,
                      ];

                      final cs = Theme.of(context).colorScheme;
                      final (statusLabel, statusBg) = switch (e.status) {
                        'active' => ('active', cs.primaryContainer),
                        'ended' => ('ended', cs.errorContainer),
                        _ => ('draft', cs.surfaceContainerHighest),
                      };

                      return Card(
                        child: ListTile(
                          title: Text(e.title),
                          subtitle: Text(lines.whereType<String>().join('\n')),
                          isThreeLine: true,
                          trailing: Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Chip(
                                label: Text(statusLabel),
                                backgroundColor: statusBg,
                              ),
                              Chip(
                                label: Text(
                                  e.isEnabled ? 'active' : 'inactive',
                                ),
                                backgroundColor: e.isEnabled
                                    ? cs.secondaryContainer
                                    : cs.surfaceContainerHighest,
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                          onTap: () => context.push('/admin/elections/${e.id}'),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _fmtDate(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

// Stat card widget showing a count with icon and label
class _StatCard extends ConsumerWidget {
  const _StatCard({
    required this.label,
    required this.valueAsync,
    required this.icon,
  });
  final String label;
  final AsyncValue<int> valueAsync;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22),
            const SizedBox(height: 6),
            valueAsync.when(
              data: (value) => FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value.toString(), style: textTheme.headlineSmall),
              ),
              loading: () => const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              error: (_, _) => const Text('—'),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: textTheme.labelSmall,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
