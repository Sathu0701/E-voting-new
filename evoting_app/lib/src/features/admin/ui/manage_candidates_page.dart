import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/user_role_providers.dart';
import '../services/admin_providers.dart';
import '../services/admin_service.dart';
import 'admin_background.dart';

class ManageCandidatesPage extends ConsumerStatefulWidget {
  const ManageCandidatesPage({super.key, required this.electionId});

  final String electionId;

  @override
  ConsumerState<ManageCandidatesPage> createState() =>
      _ManageCandidatesPageState();
}

Widget? _candidateSubtitle(
  BuildContext context, {
  required String? party,
  required String? description,
}) {
  final p = (party ?? '').trim();
  final d = (description ?? '').trim();
  if (p.isEmpty && d.isEmpty) return null;

  final lines = <String>[];
  if (p.isNotEmpty) lines.add(p);
  if (d.isNotEmpty) lines.add(d);
  return Text(lines.join('\n'), maxLines: 3, overflow: TextOverflow.ellipsis);
}

class _ManageCandidatesPageState extends ConsumerState<ManageCandidatesPage> {
  bool _busy = false;

  Future<void> _addCandidate() async {
    final nameCtrl = TextEditingController();
    final partyCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final imageUrlCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add candidate'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Display name'),
            ),
            TextField(
              controller: partyCtrl,
              decoration: const InputDecoration(labelText: 'Party (optional)'),
            ),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
              minLines: 2,
              maxLines: 4,
            ),
            TextField(
              controller: imageUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Image URL (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final svc = ref.read(adminServiceProvider);
      await svc.addCandidate(
        electionId: widget.electionId,
        displayName: nameCtrl.text,
        party: partyCtrl.text,
        description: descCtrl.text,
        imageUrl: imageUrlCtrl.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Candidate added.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteCandidate({required String candidateId}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete candidate?'),
        content: const Text(
          'This will remove the candidate from the election.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final svc = ref.read(adminServiceProvider);
      await svc.deleteCandidate(
        electionId: widget.electionId,
        candidateId: candidateId,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Candidate deleted.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editCandidate({
    required String candidateId,
    required String currentName,
    required String? currentParty,
    required String? currentDescription,
    required String? currentImageUrl,
  }) async {
    final nameCtrl = TextEditingController(text: currentName);
    final partyCtrl = TextEditingController(text: currentParty ?? '');
    final descCtrl = TextEditingController(text: currentDescription ?? '');
    final imageUrlCtrl = TextEditingController(text: currentImageUrl ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit candidate'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Display name'),
            ),
            TextField(
              controller: partyCtrl,
              decoration: const InputDecoration(labelText: 'Party (optional)'),
            ),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
              minLines: 2,
              maxLines: 4,
            ),
            TextField(
              controller: imageUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Image URL (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final svc = ref.read(adminServiceProvider);
      await svc.updateCandidate(
        electionId: widget.electionId,
        candidateId: candidateId,
        displayName: nameCtrl.text,
        party: partyCtrl.text,
        description: descCtrl.text,
        imageUrl: imageUrlCtrl.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Candidate updated.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;

    if (roleAsync.isLoading && role == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Candidates')),
        body: const AdminBackground(
          child: SafeArea(child: Center(child: CircularProgressIndicator())),
        ),
      );
    }

    if (roleAsync.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Candidates')),
        body: AdminBackground(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Cannot determine your role from Firestore.\n'
                  'Error: ${roleAsync.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (role != UserRole.admin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Candidates')),
        body: const AdminBackground(
          child: SafeArea(
            child: Center(
              child: Text('You are not authorized to manage candidates.'),
            ),
          ),
        ),
      );
    }

    final candidatesAsync = ref.watch(
      adminCandidatesProvider(widget.electionId),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Candidates'),
        actions: [
          IconButton(
            tooltip: 'View results',
            onPressed: () =>
                context.push('/elections/${widget.electionId}/results'),
            icon: const Icon(Icons.bar_chart),
          ),
          IconButton(
            tooltip: 'Add candidate',
            onPressed: _busy ? null : _addCandidate,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: AdminBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: candidatesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (candidates) {
                  if (candidates.isEmpty) {
                    return const Center(child: Text('No candidates yet.'));
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: candidates.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final c = candidates[i];
                      return Card(
                        child: ListTile(
                          title: Text(c.displayName),
                          subtitle: _candidateSubtitle(
                            context,
                            party: c.party,
                            description: c.description,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit',
                                onPressed: _busy
                                    ? null
                                    : () => _editCandidate(
                                        candidateId: c.id,
                                        currentName: c.displayName,
                                        currentParty: c.party,
                                        currentDescription: c.description,
                                        currentImageUrl: c.imageUrl,
                                      ),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                onPressed: _busy
                                    ? null
                                    : () => _deleteCandidate(candidateId: c.id),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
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
