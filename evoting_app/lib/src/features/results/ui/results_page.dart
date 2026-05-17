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
      backgroundColor: const Color(0xFF020617), // Dark SaaS base color
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'LIVE RESULTS',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.5, fontSize: 16, color: Colors.white),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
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
      return const Center(child: Text('Not signed in', style: TextStyle(color: Colors.white)));
    }

    final roleAsync = ref.watch(userRoleStreamProvider);
    final role = roleAsync.valueOrNull;

    if (roleAsync.isLoading && role == null) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFBC00FF)));
    }

    if (role != UserRole.admin) {
      return const Center(child: Text('Only admins can view election results.', style: TextStyle(color: Colors.white)));
    }

    final electionStream = client.from('elections').stream(primaryKey: ['id']).eq('id', electionId);

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: electionStream,
      builder: (context, electionSnap) {
        if (electionSnap.hasError) return Center(child: Text('Error: ${electionSnap.error}', style: const TextStyle(color: Colors.redAccent)));
        if (!electionSnap.hasData) return const Center(child: CircularProgressIndicator(color: Color(0xFFBC00FF)));

        final election = electionSnap.data!.firstOrNull;
        if (election == null) return const Center(child: Text('Election not found', style: TextStyle(color: Colors.white)));

        if (election['status'] != 'ended') {
          return const Center(child: Text('Results are available after the election ends.', style: TextStyle(color: Colors.white38)));
        }

        final candidatesStream = client.from('candidates').stream(primaryKey: ['id']).eq('election_id', electionId);
        final votesStream = client.from('votes').stream(primaryKey: ['id']).eq('election_id', electionId);

        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: candidatesStream,
          builder: (context, candSnap) {
            if (!candSnap.hasData) return const Center(child: CircularProgressIndicator(color: Color(0xFFBC00FF)));

            final candidateNames = <String, String>{
              for (final d in candSnap.data!)
                d['id'].toString(): d['name'] ?? 'Candidate',
            };

            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: votesStream,
              builder: (context, voteSnap) {
                if (!voteSnap.hasData) return const Center(child: CircularProgressIndicator(color: Color(0xFFBC00FF)));

                final perCandidate = <String, int>{};
                for (final d in voteSnap.data!) {
                  final cid = d['candidate_id']?.toString();
                  if (cid == null) continue;
                  perCandidate[cid] = (perCandidate[cid] ?? 0) + 1;
                }

                final totalVotes = perCandidate.values.fold<int>(0, (a, b) => a + b);

                return _ResultsBody(
                  totalVotes: totalVotes,
                  uniqueVoters: voteSnap.data!.length, // Note: might not be unique if not distinct, but kept original logic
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
    
    // Custom Dark SaaS Palette
    final palette = [
      const Color(0xFF00FFCC), // Teal
      const Color(0xFFBC00FF), // Purple
      const Color(0xFFFFD700), // Gold
      const Color(0xFFFF0055), // Red/Pink
      const Color(0xFF00E5FF), // Cyan
    ];

    final bars = <BarChartGroupData>[];
    double maxVotes = 0;
    for (var i = 0; i < entries.length; i++) {
      if (entries[i].value > maxVotes) maxVotes = entries[i].value.toDouble();
      final color = palette[i % palette.length];
      bars.add(BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: entries[i].value.toDouble(),
            gradient: LinearGradient(
              begin: Alignment.bottomCenter, 
              end: Alignment.topCenter, 
              colors: [color.withOpacity(0.2), color]
            ),
            width: 22,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            backDrawRodData: BackgroundBarChartRodData(
              show: true, 
              toY: (totalVotes > 0 ? totalVotes.toDouble() : 1) * 1.2, 
              color: Colors.white.withOpacity(0.02)
            ),
          ),
        ],
      ));
    }

    if (maxVotes == 0) maxVotes = 1; // prevent 0 maxY

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      physics: const BouncingScrollPhysics(),
      children: [
        // Top Metric Cards
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.03),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.05)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TOTAL VOTES', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                    const SizedBox(height: 8),
                    Text(
                      totalVotes.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},'),
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.03),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.05)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TURNOUT', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                    const SizedBox(height: 8),
                    Text(
                      uniqueVoters.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},'),
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        
        const SizedBox(height: 32),
        
        if (entries.isEmpty)
          Container(
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.01),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.03)),
            ),
            child: const Text('NO VOTES YET', style: TextStyle(color: Colors.white24, fontWeight: FontWeight.w900, letterSpacing: 2.0)),
          ),
          
        if (entries.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.02),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withOpacity(0.05)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('VOTE DISTRIBUTION', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 2.0)),
                const SizedBox(height: 32),
                SizedBox(
                  height: 220,
                  child: BarChart(
                    BarChartData(
                      alignment: BarChartAlignment.spaceAround,
                      maxY: maxVotes * 1.2,
                      barGroups: bars,
                      barTouchData: BarTouchData(
                        enabled: true,
                        touchTooltipData: BarTouchTooltipData(
                          getTooltipItem: (group, groupIndex, rod, rodIndex) {
                            final name = candidateNames[entries[group.x].key] ?? entries[group.x].key;
                            return BarTooltipItem(
                              '$name\n',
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
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              final idx = value.toInt();
                              if (idx < 0 || idx >= entries.length) return const SizedBox.shrink();
                              final name = candidateNames[entries[idx].key] ?? entries[idx].key;
                              final shortName = name.split(' ').first;
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  shortName, 
                                  style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w600)
                                ),
                              );
                            },
                            reservedSize: 28,
                          ),
                        ),
                        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: (maxVotes / 4).clamp(1.0, double.infinity),
                        getDrawingHorizontalLine: (value) => FlLine(color: Colors.white.withOpacity(0.05), strokeWidth: 1),
                      ),
                      borderData: FlBorderData(show: false),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                ...entries.map((e) {
                  final i = entries.indexOf(e);
                  final color = palette[i % palette.length];
                  final pctValue = totalVotes == 0 ? 0.0 : (e.value / totalVotes);
                  final pctString = (pctValue * 100).toStringAsFixed(1);
                  final name = candidateNames[e.key] ?? e.key;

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
                                name, 
                                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${e.value}', 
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
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        const SizedBox(height: 40),
      ],
    );
  }
}
