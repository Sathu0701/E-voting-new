import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/widgets/themed_image_background.dart';
import '../services/vote_service.dart';

class VoteConfirmPage extends ConsumerStatefulWidget {
  const VoteConfirmPage({
    super.key,
    required this.electionId,
    required this.candidateId,
  });

  final String electionId;
  final String candidateId;

  @override
  ConsumerState<VoteConfirmPage> createState() => _VoteConfirmPageState();
}

class _VoteConfirmPageState extends ConsumerState<VoteConfirmPage> {
  bool _busy = false;

  String _friendlyError(Object e) {
    if (e is StateError) return e.message;
    return e.toString();
  }

  Future<void> _castVote(String candidateName) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm vote'),
        content: Text(
          'Submit your vote for "$candidateName"? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final voteId = await ref
          .read(voteServiceProvider)
          .castVote(
            electionId: widget.electionId,
            candidateId: widget.candidateId,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Vote submitted. Receipt: $voteId')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;

    if (roleAsync.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Confirm vote')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Cannot determine your role.\n\nError: ${roleAsync.error}',
            ),
          ),
        ),
      );
    }

    if (role == null && roleAsync.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (role == UserRole.admin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Confirm vote')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('Admins are not allowed to vote.'),
          ),
        ),
      );
    }

    if (role == UserRole.unknown) {
      return const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Cannot vote because your account role is missing/invalid. Ask an admin/operator to fix your profile.',
            ),
          ),
        ),
      );
    }

    final candidateName = widget.candidateId;

    return Scaffold(
      appBar: AppBar(title: const Text('Confirm vote')),
      body: ThemedImageBackground(
        imageAssetPath: 'assets/images/vote_box.png',
        overlayColor: Colors.black.withValues(alpha: 0.22),
        gradient: const LinearGradient(
          colors: [Colors.black54, Colors.transparent],
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
        ),
        blurSigma: 1.0,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: ListTile(
                    title: Text(candidateName),
                    subtitle: Text('Candidate ID: ${widget.candidateId}'),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : () => _castVote(candidateName),
                  child: _busy
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(),
                        )
                      : const Text('Submit vote'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
