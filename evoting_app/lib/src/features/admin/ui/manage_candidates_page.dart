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
  return Text(
    lines.join('\n'), 
    maxLines: 3, 
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(color: Colors.white54, height: 1.4),
  );
}

class _ManageCandidatesPageState extends ConsumerState<ManageCandidatesPage> {
  bool _busy = false;

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white60, fontSize: 14),
      filled: true,
      fillColor: Colors.white.withOpacity(0.05),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFBC00FF)),
      ),
    );
  }

  Future<void> _addCandidate() async {
    final nameCtrl = TextEditingController();
    final partyCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final imageUrlCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.white.withOpacity(0.1))),
        title: const Text('Add candidate', style: TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Display name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: partyCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Party (optional)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Description (optional)'),
                minLines: 2,
                maxLines: 4,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: imageUrlCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Image URL (optional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFBC00FF)),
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Candidate added.'), backgroundColor: Color(0xFFBC00FF))
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.redAccent)
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteCandidate({required String candidateId}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.white.withOpacity(0.1))),
        title: const Text('Delete candidate?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'This will remove the candidate from the election.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Candidate deleted.'), backgroundColor: Color(0xFFBC00FF))
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.redAccent)
      );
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
        backgroundColor: const Color(0xFF1E1E24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.white.withOpacity(0.1))),
        title: const Text('Edit candidate', style: TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Display name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: partyCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Party (optional)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Description (optional)'),
                minLines: 2,
                maxLines: 4,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: imageUrlCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Image URL (optional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFBC00FF)),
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Candidate updated.'), backgroundColor: Color(0xFFBC00FF))
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.redAccent)
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;

    final customAppBar = AppBar(
      title: const Text(
        'Candidates',
        style: TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      backgroundColor: Colors.transparent,
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      actions: [
        IconButton(
          tooltip: 'View results',
          onPressed: () => context.push('/elections/${widget.electionId}/results'),
          icon: const Icon(Icons.bar_chart, color: Colors.white),
        ),
        IconButton(
          tooltip: 'Add candidate',
          onPressed: _busy ? null : _addCandidate,
          icon: const Icon(Icons.add, color: Colors.white),
        ),
      ],
    );

    if (roleAsync.isLoading && role == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: customAppBar,
        body: const AdminBackground(
          child: SafeArea(child: Center(child: CircularProgressIndicator(color: Color(0xFFBC00FF)))),
        ),
      );
    }

    if (roleAsync.hasError) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: customAppBar,
        body: AdminBackground(
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Cannot determine your role from Firestore.\n'
                  'Error: ${roleAsync.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (role != UserRole.admin) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: customAppBar,
        body: const AdminBackground(
          child: SafeArea(
            child: Center(
              child: Text(
                'You are not authorized to manage candidates.',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
      );
    }

    final candidatesAsync = ref.watch(adminCandidatesProvider(widget.electionId));

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: customAppBar,
      body: AdminBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: candidatesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFFBC00FF))),
                error: (e, _) => Center(child: Text('Error: $e', style: const TextStyle(color: Colors.white))),
                data: (candidates) {
                  if (candidates.isEmpty) {
                    return const Center(child: Text('No candidates yet.', style: TextStyle(color: Colors.white54)));
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    itemCount: candidates.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final c = candidates[i];
                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.02),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white.withOpacity(0.05)),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          title: Text(
                            c.displayName,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16),
                          ),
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
                                icon: const Icon(Icons.edit_outlined, color: Colors.white70),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                onPressed: _busy ? null : () => _deleteCandidate(candidateId: c.id),
                                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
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
