import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../services/admin_service.dart';
import 'admin_background.dart';

class AdminElectionPage extends ConsumerWidget {
  const AdminElectionPage({super.key, required this.electionId});

  final String electionId;

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref, {
    required String status,
  }) async {
    final svc = ref.read(adminServiceProvider);

    try {
      await svc.setElectionStatus(electionId: electionId, status: status);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Election status set to "$status".')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _setEnabled(
    BuildContext context,
    WidgetRef ref, {
    required bool isEnabled,
  }) async {
    final svc = ref.read(adminServiceProvider);

    try {
      await svc.setElectionEnabled(
        electionId: electionId,
        isEnabled: isEnabled,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEnabled ? 'Election enabled.' : 'Election disabled.'),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Election')),
      body: AdminBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: kDemoMode
                  ? _DemoAdminElection(electionId: electionId)
                  : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: ref
                          .read(firestoreProvider)
                          .doc('elections/$electionId')
                          .snapshots(),
                      builder: (context, snap) {
                        if (snap.hasError) {
                          return Center(child: Text('Error: ${snap.error}'));
                        }
                        if (!snap.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final data = snap.data!.data();
                        if (data == null) {
                          return const Center(
                            child: Text('Election not found'),
                          );
                        }

                        final title = (data['title'] as String?) ?? 'Untitled';
                        final desc = data['description'] as String?;
                        final district = data['district'] as String?;
                        final rawStatus = data['status'] as String?;
                        final status = (rawStatus == null || rawStatus.isEmpty)
                            ? 'draft'
                            : rawStatus;
                        final isEnabled =
                            (data['isActive'] as bool?) ??
                            (data['isEnabled'] as bool?) ??
                            true;

                        final startDate =
                            data['startTime'] ?? data['startDate'];
                        final endDate = data['endTime'] ?? data['endDate'];
                        final starts = startDate is Timestamp
                            ? startDate.toDate()
                            : null;
                        final ends = endDate is Timestamp
                            ? endDate.toDate()
                            : null;

                        final cs = Theme.of(context).colorScheme;
                        final (statusLabel, statusBg) = switch (status) {
                          'active' => ('active', cs.primaryContainer),
                          'ended' => ('ended', cs.errorContainer),
                          _ => ('draft', cs.surfaceContainerHighest),
                        };

                        return ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text(
                              title,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Chip(
                                  label: Text('Status: $statusLabel'),
                                  backgroundColor: statusBg,
                                ),
                                Chip(
                                  label: Text(
                                    isEnabled ? 'Active' : 'Inactive',
                                  ),
                                  backgroundColor: isEnabled
                                      ? cs.secondaryContainer
                                      : cs.surfaceContainerHighest,
                                ),
                              ],
                            ),
                            if (district != null &&
                                district.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text('District: ${district.trim()}'),
                            ],
                            if (starts != null || ends != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                '${starts == null ? "" : _fmtDate(starts)}'
                                '${starts != null && ends != null ? " → " : ""}'
                                '${ends == null ? "" : _fmtDate(ends)}',
                              ),
                            ],
                            if (desc != null && desc.trim().isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(desc),
                            ],
                            const SizedBox(height: 24),
                            FilledButton(
                              onPressed: () => context.push(
                                '/admin/elections/$electionId/edit',
                              ),
                              child: const Text('Edit election'),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.tonal(
                              onPressed: status == 'draft'
                                  ? () => _setStatus(
                                      context,
                                      ref,
                                      status: 'active',
                                    )
                                  : status == 'active'
                                  ? () => _setStatus(
                                      context,
                                      ref,
                                      status: 'ended',
                                    )
                                  : null,
                              child: Text(
                                status == 'draft'
                                    ? 'Activate election'
                                    : status == 'active'
                                    ? 'End election'
                                    : 'Election ended',
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.tonal(
                              onPressed: () => _setEnabled(
                                context,
                                ref,
                                isEnabled: !isEnabled,
                              ),
                              child: Text(
                                isEnabled
                                    ? 'Deactivate election'
                                    : 'Activate election',
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.tonal(
                              onPressed: () => context.push(
                                '/admin/elections/$electionId/candidates',
                              ),
                              child: const Text('Manage candidates'),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: status == 'ended'
                                  ? () => context.push(
                                      '/elections/$electionId/results',
                                    )
                                  : null,
                              child: const Text('View results'),
                            ),
                          ],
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

class _DemoAdminElection extends ConsumerWidget {
  const _DemoAdminElection({required this.electionId});

  final String electionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final election = ref.watch(demoElectionProvider(electionId));
    if (election == null) {
      return const Center(child: Text('Election not found'));
    }

    final status = election.status;
    final cs = Theme.of(context).colorScheme;
    final (statusLabel, statusBg) = switch (status) {
      'active' => ('active', cs.primaryContainer),
      'ended' => ('ended', cs.errorContainer),
      _ => ('draft', cs.surfaceContainerHighest),
    };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(election.name, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Chip(label: Text('Status: $statusLabel'), backgroundColor: statusBg),
        if ((election.description ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(election.description!),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => context.push('/admin/elections/$electionId/edit'),
          child: const Text('Edit election'),
        ),
        const SizedBox(height: 12),
        FilledButton.tonal(
          onPressed: () =>
              context.push('/admin/elections/$electionId/candidates'),
          child: const Text('Manage candidates'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: status == 'ended'
              ? () => context.push('/elections/$electionId/results')
              : null,
          child: const Text('View results'),
        ),
      ],
    );
  }
}

String _fmtDate(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}
