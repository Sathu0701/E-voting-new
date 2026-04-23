import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';

import '../services/admin_providers.dart';
import 'admin_background.dart';

class AdminResultsPage extends ConsumerWidget {
  const AdminResultsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final electionsAsync = ref.watch(adminElectionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Election Results')),
      body: AdminBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: electionsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (elections) {
                  final endedElections = elections
                      .where((e) => e.status == 'ended')
                      .toList();
                  if (endedElections.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.event_note_outlined,
                              size: 64,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No ended elections yet',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Results will be displayed here after elections end.',
                              style: Theme.of(context).textTheme.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: endedElections.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final election = endedElections[index];
                      return _ElectionResultCard(
                        electionId: election.id,
                        title: election.title,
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

class _ElectionResultCard extends ConsumerWidget {
  const _ElectionResultCard({required this.electionId, required this.title});
  final String electionId;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(adminElectionResultsProvider(electionId));
    final cs = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            resultsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text('Error loading results: $e'),
              data: (results) {
                if (results.isEmpty) {
                  return const Center(child: Text('No candidates or no votes'));
                }

                final totalVotes = results.fold<int>(
                  0,
                  (sum, r) => sum + r.votes,
                );

                final palette = <Color>[
                  cs.primary,
                  cs.secondary,
                  cs.tertiary,
                  cs.error,
                  cs.primaryContainer,
                  cs.secondaryContainer,
                  cs.tertiaryContainer,
                  cs.errorContainer,
                ];
                Color colorFor(int i) => palette[i % palette.length];

                final sorted = [...results]
                  ..sort((a, b) => b.votes.compareTo(a.votes));

                final barGroups = <BarChartGroupData>[
                  for (var i = 0; i < sorted.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: sorted[i].votes.toDouble(),
                          width: 14,
                          color: colorFor(i),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                ];

                final pieSections = <PieChartSectionData>[
                  for (var i = 0; i < sorted.length; i++)
                    PieChartSectionData(
                      color: colorFor(i),
                      value: sorted[i].votes.toDouble(),
                      title: totalVotes > 0
                          ? '${(sorted[i].votes / totalVotes * 100).toStringAsFixed(0)}%'
                          : '',
                      radius: 40,
                      titleStyle: Theme.of(
                        context,
                      ).textTheme.labelSmall?.copyWith(color: cs.onPrimary),
                    ),
                ];

                final indexByCandidateId = <String, int>{
                  for (var i = 0; i < sorted.length; i++)
                    sorted[i].candidateId: i,
                };

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 140,
                            child: BarChart(
                              BarChartData(
                                barTouchData: BarTouchData(enabled: false),
                                gridData: const FlGridData(show: false),
                                borderData: FlBorderData(show: false),
                                titlesData: const FlTitlesData(show: false),
                                barGroups: barGroups,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          height: 140,
                          width: 140,
                          child: PieChart(
                            PieChartData(
                              sectionsSpace: 2,
                              centerSpaceRadius: 0,
                              sections: pieSections,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Total votes: $totalVotes',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    ...sorted.map((result) {
                      final idx = indexByCandidateId[result.candidateId] ?? 0;
                      final color = colorFor(idx);
                      final percentage = totalVotes > 0
                          ? (result.votes / totalVotes * 100).toStringAsFixed(1)
                          : '0.0';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    result.name,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelMedium,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (result.party != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      result.party!,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${result.votes} votes',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelMedium,
                                  ),
                                  Text(
                                    '$percentage%',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
