import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/auth/user_profile_providers.dart';
import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/regions/election_policy.dart';
import '../../../core/widgets/error_panel.dart';
import '../../../core/widgets/loading_with_hint.dart';

class ElectionDetailPage extends ConsumerWidget {
  const ElectionDetailPage({super.key, required this.electionId});

  final String electionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;
    final canVote = role == UserRole.voter;
    final profileAsync = ref.watch(userProfileStreamProvider);
    final profile = profileAsync.valueOrNull;
    final voterRegionKeys = profile?.regionKeys ?? const <String>[];
    final voterVerified = profile?.verified ?? false;
    final alreadyVoted = (role == UserRole.voter) && (profile?.hasVoted?[electionId] == true);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Election'),
        actions: [
          IconButton(
            tooltip: 'Results',
            onPressed: () => context.push('/elections/$electionId/results'),
            icon: const Icon(Icons.bar_chart),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: kDemoMode
                ? _DemoElectionDetail(electionId: electionId)
                : Builder(builder: (context) {
                    final client = ref.read(supabaseClientProvider);
                    
                    return StreamBuilder<List<Map<String, dynamic>>>(
                      stream: client.from('elections').stream(primaryKey: ['id']).eq('id', electionId),
                      builder: (context, electionSnap) {
                        if (electionSnap.hasError) return ErrorPanel(error: electionSnap.error!, title: 'Cannot load election');
                        if (!electionSnap.hasData) return const LoadingWithHint(label: 'Loading election…');

                        final data = electionSnap.data!.firstOrNull;
                        if (data == null) return const Center(child: Text('Election not found'));

                        final title = data['title'] ?? 'Untitled';
                        final regionKey = data['region_key'] as String?;
                        final status = data['status'] ?? 'draft';
                        
                        final start = DateTime.tryParse(data['start_date'] ?? '');
                        final end = DateTime.tryParse(data['end_date'] ?? '');
                        final now = DateTime.now();
                        final timeOk = start != null && end != null && !now.isBefore(start) && !now.isAfter(end);
                        
                        final voterRegionOk = role != UserRole.voter || (regionKey != null && voterRegionKeys.contains(regionKey));

                        return StreamBuilder<List<Map<String, dynamic>>>(
                          stream: client.from('candidates').stream(primaryKey: ['id']).eq('election_id', electionId),
                          builder: (context, candSnap) {
                            if (candSnap.hasError) return ErrorPanel(error: candSnap.error!, title: 'Cannot load candidates');
                            if (!candSnap.hasData) return const LoadingWithHint(label: 'Loading candidates…');

                            final candidates = candSnap.data!;
                            final votingEnabled = status == 'active' && canVote && timeOk && voterVerified && !alreadyVoted && voterRegionOk;

                            return ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                                Text(title, style: Theme.of(context).textTheme.headlineSmall),
                                const SizedBox(height: 6),
                                Text('Status: $status'),
                                if (!timeOk) Text('Voting window: ${start?.toLocal()} → ${end?.toLocal()}', style: Theme.of(context).textTheme.bodySmall),
                                if (role == UserRole.voter && !voterVerified) const Text('Verify your profile with an admin to vote.', style: TextStyle(color: Colors.red)),
                                if (alreadyVoted) const Text('You have already voted.', style: TextStyle(color: Colors.green)),
                                
                                const SizedBox(height: 16),
                                Text('Candidates', style: Theme.of(context).textTheme.titleMedium),
                                const SizedBox(height: 8),
                                ...candidates.map((c) => Card(
                                  child: ListTile(
                                    title: Text(c['name'] ?? 'Unnamed'),
                                    subtitle: Text(c['party'] ?? ''),
                                    enabled: votingEnabled,
                                    trailing: votingEnabled ? const Icon(Icons.how_to_vote) : null,
                                    onTap: votingEnabled ? () => context.push('/elections/$electionId/vote/${c['id']}') : null,
                                  ),
                                )),
                              ],
                            );
                          },
                        );
                      },
                    );
                  }),
          ),
        ),
      ),
    );
  }
}

class _DemoElectionDetail extends ConsumerWidget {
  const _DemoElectionDetail({required this.electionId});
  final String electionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;
    final canVote = role == UserRole.voter;

    final election = ref.watch(demoElectionProvider(electionId));
    final candidates = ref.watch(demoCandidatesProvider(electionId));

    return election == null
        ? const Center(child: Text('Election not found'))
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(election.name, style: Theme.of(context).textTheme.headlineSmall),
              Text('Status: ${election.status}'),
              const SizedBox(height: 16),
              Text('Candidates', style: Theme.of(context).textTheme.titleMedium),
              ...candidates.map((c) {
                final enabled = election.status == 'active' && canVote;
                return Card(
                  child: ListTile(
                    title: Text(c.displayName),
                    subtitle: Text(c.party ?? ''),
                    enabled: enabled,
                    onTap: enabled ? () => context.push('/elections/$electionId/vote/${c.id}') : null,
                  ),
                );
              }),
            ],
          );
  }
}
