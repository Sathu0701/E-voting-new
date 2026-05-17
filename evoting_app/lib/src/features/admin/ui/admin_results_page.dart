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
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'ELECTION RESULTS', 
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.5, fontSize: 16, color: Colors.white)
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: AdminBackground(
        child: SafeArea(
          child: electionsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFFBC00FF))),
            error: (e, _) => Center(child: Text('Error: $e', style: const TextStyle(color: Colors.redAccent))),
            data: (elections) {
              if (elections.isEmpty) {
                return const Center(
                  child: Text('No election data available', style: TextStyle(color: Colors.white38))
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                itemCount: elections.length,
                itemBuilder: (context, index) {
                  final election = elections[index];
                  return _PremiumResultCard(electionId: election.id, title: election.title, status: election.status);
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PremiumResultCard extends ConsumerWidget {
  final String electionId;
  final String title;
  final String status;

  const _PremiumResultCard({required this.electionId, required this.title, required this.status});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(adminElectionResultsProvider(electionId));
    final isLive = status == 'active';
    final isEnded = status == 'ended';
    
    final accent = isLive 
        ? const Color(0xFF00FFCC) 
        : isEnded 
            ? const Color(0xFFFF0055) 
            : const Color(0xFFFFB300);
            
    final statusText = isLive 
        ? 'LIVE' 
        : isEnded 
            ? 'CONCLUDED' 
            : 'DRAFT';

    return Container(
      margin: const EdgeInsets.only(bottom: 32),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.15), 
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: accent.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(isLive ? Icons.sensors : isEnded ? Icons.gavel : Icons.edit_note, color: accent, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      statusText, 
                      style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5)
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title.toUpperCase(), 
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 1.0)
                )
              ),
            ],
          ),
          const SizedBox(height: 32),
          resultsAsync.when(
            loading: () => const SizedBox(height: 200, child: Center(child: CircularProgressIndicator(color: Color(0xFFBC00FF)))),
            error: (e, _) => Text('Error: $e', style: const TextStyle(color: Colors.redAccent)),
            data: (results) {
              if (results.isEmpty) {
                return Container(
                  height: 120,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.01),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.03)),
                  ),
                  child: const Text('AWAITING DATA', style: TextStyle(color: Colors.white24, fontWeight: FontWeight.w900, letterSpacing: 2.0)),
                );
              }

              final totalVotes = results.fold<int>(0, (sum, r) => sum + r.votes);
              final sorted = [...results]..sort((a, b) => b.votes.compareTo(a.votes));
              
              // Custom Dark SaaS Palette
              final palette = [
                const Color(0xFF00FFCC), // Teal
                const Color(0xFFBC00FF), // Purple
                const Color(0xFFFFD700), // Gold
                const Color(0xFFFF0055), // Red/Pink
                const Color(0xFF00E5FF), // Cyan
              ];
              
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Total Votes Hero Metric
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.03),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'TOTAL VOTES', 
                          style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.5)
                        ),
                        Text(
                          totalVotes.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},'),
                          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  
                  // Interactive Bar Chart
                  if (totalVotes > 0) ...[
                    SizedBox(
                      height: 220,
                      child: BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          maxY: sorted.first.votes.toDouble() * 1.2,
                          barTouchData: BarTouchData(
                            enabled: true,
                            touchTooltipData: BarTouchTooltipData(
                              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                return BarTooltipItem(
                                  '${sorted[group.x].name}\n',
                                  const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  children: [
                                    TextSpan(
                                      text: '${rod.toY.toInt()} votes',
                                      style: TextStyle(color: palette[group.x % palette.length], fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          titlesData: FlTitlesData(
                            show: true,
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (double value, TitleMeta meta) {
                                  final index = value.toInt();
                                  if (index >= 0 && index < sorted.length) {
                                    final name = sorted[index].name;
                                    final shortName = name.split(' ').first;
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 8.0),
                                      child: Text(
                                        shortName, 
                                        style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w600)
                                      ),
                                    );
                                  }
                                  return const Text('');
                                },
                                reservedSize: 28,
                              ),
                            ),
                            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          ),
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            horizontalInterval: (sorted.first.votes.toDouble() / 4).clamp(1.0, double.infinity),
                            getDrawingHorizontalLine: (value) => FlLine(color: Colors.white.withOpacity(0.05), strokeWidth: 1),
                          ),
                          borderData: FlBorderData(show: false),
                          barGroups: List.generate(sorted.length, (i) {
                            final color = palette[i % palette.length];
                            return BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: sorted[i].votes.toDouble(),
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter, 
                                    end: Alignment.topCenter, 
                                    colors: [color.withOpacity(0.2), color]
                                  ),
                                  width: 22,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                  backDrawRodData: BackgroundBarChartRodData(
                                    show: true, 
                                    toY: sorted.first.votes.toDouble() * 1.2, 
                                    color: Colors.white.withOpacity(0.02)
                                  ),
                                ),
                              ],
                            );
                          }),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                  
                  // Candidate Detailed Breakdowns
                  ...sorted.map((r) {
                    final i = sorted.indexOf(r);
                    final color = palette[i % palette.length];
                    final pctValue = totalVotes > 0 ? (r.votes / totalVotes) : 0.0;
                    final pctString = (pctValue * 100).toStringAsFixed(1);
                    
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(color: color.withOpacity(0.5), blurRadius: 6, spreadRadius: 1),
                                  ]
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  r.name, 
                                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${r.votes}', 
                                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                'votes', 
                                style: TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.w600)
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: pctValue,
                                    backgroundColor: Colors.white.withOpacity(0.05),
                                    valueColor: AlwaysStoppedAnimation<Color>(color),
                                    minHeight: 6,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              SizedBox(
                                width: 45,
                                child: Text(
                                  '$pctString%', 
                                  style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w800),
                                  textAlign: TextAlign.right,
                                ),
                              ),
                            ],
                          ),
                          if (r.party != null && r.party!.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              r.party!.trim(), 
                              style: const TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w500)
                            ),
                          ]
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
    );
  }
}
