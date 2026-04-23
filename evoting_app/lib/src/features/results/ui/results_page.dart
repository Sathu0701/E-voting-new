import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/auth/user_role_providers.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/supabase/supabase_providers.dart';

class ResultsPage extends ConsumerWidget {
  const ResultsPage({super.key, required this.electionId});

  final String electionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live results')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: kDemoMode
                ? _DemoResults(electionId: electionId)
                : _SupabaseResults(electionId: electionId),
          ),
        ),
      ),
    );
  }
}

class _DemoResults extends ConsumerWidget {
  const _DemoResults({required this.electionId});

  final String electionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(demoResultsProvider(electionId));
    final candidates = ref.watch(demoCandidatesProvider(electionId));
    final totalVotes = results.totalVotes;
    final uniqueVoters = results.uniqueVoters;
    final candidateNames = {for (final c in candidates) c.id: c.displayName};
    return _ResultsBody(
      totalVotes: totalVotes,
      uniqueVoters: uniqueVoters,
      candidateNames: candidateNames,
      perCandidate: results.perCandidate,
    );
  }
}

class _SupabaseResults extends ConsumerWidget {
  const _SupabaseResults({required this.electionId});

  final String electionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final client = ref.read(supabaseClientProvider);
    final user = client.auth.currentUser;
    if (user == null) {
      return const Center(child: Text('Not signed in'));
    }

    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;

    if (roleAsync.isLoading && role == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (role != UserRole.admin) {
      return const Center(child: Text('Only admins can view election results.'));
    }

    final electionStream = client.from('elections').stream(primaryKey: ['id']).eq('id', electionId);

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: electionStream,
      builder: (context, electionSnap) {
        if (electionSnap.hasError) return Center(child: Text('Error: ${electionSnap.error}'));
        if (!electionSnap.hasData) return const Center(child: CircularProgressIndicator());

        final election = electionSnap.data!.firstOrNull;
        if (election == null) return const Center(child: Text('Election not found'));

        if (election['status'] != 'ended') {
          return const Center(child: Text('Results are available after the election ends.'));
        }

        final candidatesStream = client.from('candidates').stream(primaryKey: ['id']).eq('election_id', electionId);
        final votesStream = client.from('votes').stream(primaryKey: ['id']).eq('election_id', electionId);

        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: candidatesStream,
          builder: (context, candSnap) {
            if (!candSnap.hasData) return const Center(child: CircularProgressIndicator());

            final candidateNames = <String, String>{
              for (final d in candSnap.data!)
                d['id'].toString(): d['name'] ?? 'Candidate',
            };

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: votesStream,
              builder: (context, voteSnap) {
                if (!voteSnap.hasData) return const Center(child: CircularProgressIndicator());

                final perCandidate = <String, int>{};
                for (final d in voteSnap.data!) {
                  final cid = d['candidate_id']?.toString();
                  if (cid == null) continue;
                  perCandidate[cid] = (perCandidate[cid] ?? 0) + 1;
                }

                final totalVotes = perCandidate.values.fold<int>(0, (a, b) => a + b);

                return _ResultsBody(
                  totalVotes: totalVotes,
                  uniqueVoters: voteSnap.data!.length,
                  candidateNames: candidateNames,
                  perCandidate: perCandidate,
                );
              },
            );
          },
        );
      },
    );
  }
}

class _ResultsBody extends StatelessWidget {
  const _ResultsBody({
    required this.totalVotes,
    required this.uniqueVoters,
    required this.candidateNames,
    required this.perCandidate,
  });

  final int totalVotes;
  final int uniqueVoters;
  final Map<String, String> candidateNames;
  final Map<String, int> perCandidate;

  @override
  Widget build(BuildContext context) {
    final entries = perCandidate.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final bars = <BarChartGroupData>[];
    for (var i = 0; i < entries.length; i++) {
      bars.add(BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: entries[i].value.toDouble(),
            width: 18,
            borderRadius: BorderRadius.circular(6),
          ),
        ],
      ));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Total votes: $totalVotes', style: Theme.of(context).textTheme.titleLarge),
        Text('Turnout: $uniqueVoters'),
        const SizedBox(height: 16),
        if (entries.isEmpty) const Text('No votes yet.'),
        if (entries.isNotEmpty)
          AspectRatio(
            aspectRatio: 1.7,
            child: BarChart(
              BarChartData(
                barGroups: bars,
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= entries.length) return const SizedBox.shrink();
                        final name = candidateNames[entries[idx].key] ?? entries[idx].key;
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(name, overflow: TextOverflow.ellipsis),
                        );
                      },
                    ),
                  ),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        ...entries.map((e) {
          final pct = totalVotes == 0 ? 0 : (e.value / totalVotes * 100);
          return ListTile(
            title: Text(candidateNames[e.key] ?? e.key),
            trailing: Text('${e.value} (${pct.toStringAsFixed(1)}%)'),
          );
        }),
      ],
    );
  }
}
