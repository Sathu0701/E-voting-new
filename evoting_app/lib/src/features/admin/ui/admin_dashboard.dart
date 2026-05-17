import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/widgets/error_panel.dart';
import '../../../core/blockchain/vote_chain_service.dart';
import '../../../core/widgets/loading_with_hint.dart';
import '../services/admin_providers.dart';

class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(userRoleAccessStateProvider);
    final accentColor = const Color(0xFF00F2FF); // Electric Cyan

    if (access.status == UserRoleAccessStatus.loading) {
      return const Scaffold(
        backgroundColor: Color(0xFF020617),
        body: LoadingWithHint(label: 'Loading Authority...', hint: 'Establishing secure session...'),
      );
    }

    if (access.status == UserRoleAccessStatus.error || access.status != UserRoleAccessStatus.admin) {
       if (access.status != UserRoleAccessStatus.admin) {
          WidgetsBinding.instance.addPostFrameCallback((_) => context.go('/home'));
       }
       return const Scaffold(backgroundColor: Color(0xFF020617), body: Center(child: CircularProgressIndicator()));
    }

    final electionsAsync = ref.watch(adminElectionsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('ADMIN', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2, color: Colors.white, fontSize: 16)),
        backgroundColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        actions: [
          _buildActionBtn(Icons.verified_user_rounded, 'Voters', () => context.push('/admin/voters')),
          _buildActionBtn(Icons.link_rounded, 'Blockchain', () => _showBlockchainVerify(context, ref)),
          IconButton(
            icon: const Icon(Icons.power_settings_new_rounded, color: Colors.redAccent),
            onPressed: () async {
              await ref.read(authControllerProvider).signOut();
              if (context.mounted) context.go('/auth');
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: accentColor,
        onPressed: () => context.push('/admin/create-election'),
        child: const Icon(Icons.add_rounded, color: Colors.black, size: 32),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.8, -0.6),
                  radius: 1.2,
                  colors: [Color(0xFF1E293B), Color(0xFF020617)],
                ),
              ),
            ),
          ),
          
          SafeArea(
            child: electionsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e', style: const TextStyle(color: Colors.white))),
              data: (elections) {
                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('DASHBOARD OVERVIEW', style: TextStyle(color: accentColor, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 2)),
                                    const SizedBox(height: 4),
                                    const Text('Live Analytics', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                                  ],
                                ),
                                _PulsingAnalyticsButton(onTap: () => context.push('/admin/results')),
                              ],
                            ),
                            const SizedBox(height: 32),
                            _buildPremiumStatsGrid(ref),
                          ],
                        ),
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                        child: Row(
                          children: [
                            const Text('ACTIVE ELECTIONS', style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 2)),
                            const SizedBox(width: 12),
                            Expanded(child: Divider(color: Colors.white.withOpacity(0.05))),
                          ],
                        ),
                      ),
                    ),

                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => _buildCrispElectionCard(context, elections[index]),
                          childCount: elections.length,
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 100)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBtn(IconData icon, String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.03),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: Colors.white70),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumStatsGrid(WidgetRef ref) {
    final voters = ref.watch(adminTotalVotersProvider);
    final votes = ref.watch(adminTotalVotesProvider);
    final active = ref.watch(adminActiveElectionsCountProvider);

    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1,
      children: [
        _buildPremiumStatCard('VOTERS', voters, Icons.people_alt_rounded, const Color(0xFF00F2FF)),
        _buildPremiumStatCard('VOTES', votes, Icons.how_to_vote_rounded, const Color(0xFFBC00FF)),
        _buildPremiumStatCard('ACTIVE', active, Icons.bolt_rounded, const Color(0xFFFFD700)),
      ],
    );
  }

  Widget _buildPremiumStatCard(String label, AsyncValue<int> value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
        boxShadow: [
          BoxShadow(color: color.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 12),
          value.when(
            data: (v) => FittedBox(child: Text(v.toString(), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900))),
            loading: () => const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            error: (_, __) => const Text('—', style: TextStyle(color: Colors.white38)),
          ),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: color.withOpacity(0.5), fontSize: 8, fontWeight: FontWeight.w800, letterSpacing: 1)),
        ],
      ),
    );
  }

  Widget _buildCrispElectionCard(BuildContext context, dynamic election) {
    final isLive = election.status == 'active';
    final accent = isLive ? const Color(0xFF00F2FF) : Colors.white24;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: () => context.push('/admin/elections/${election.id}'),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.02),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Container(
                  width: 4,
                  margin: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                    boxShadow: [if (isLive) BoxShadow(color: accent.withOpacity(0.5), blurRadius: 8)],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(isLive ? 'LIVE' : 'ARCHIVED', style: TextStyle(color: accent, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                            const Spacer(),
                            Icon(Icons.location_on_rounded, size: 12, color: Colors.white.withOpacity(0.3)),
                            const SizedBox(width: 4),
                            Text(election.district.toUpperCase(), style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(election.title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(election.description ?? 'No description provided', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 13)),
                      ],
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: Colors.white.withOpacity(0.1)),
                const SizedBox(width: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PulsingAnalyticsButton extends StatefulWidget {
  final VoidCallback onTap;
  const _PulsingAnalyticsButton({required this.onTap});

  @override
  State<_PulsingAnalyticsButton> createState() => _PulsingAnalyticsButtonState();
}

class _PulsingAnalyticsButtonState extends State<_PulsingAnalyticsButton> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(30),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF00F2FF).withOpacity(0.3 + (0.4 * _animation.value))),
              boxShadow: [
                BoxShadow(color: const Color(0xFF00F2FF).withOpacity(0.4 * _animation.value), blurRadius: 15 * _animation.value, spreadRadius: 2 * _animation.value),
              ],
            ),
            child: const Icon(Icons.analytics_rounded, color: Color(0xFF00F2FF), size: 28),
          ),
        );
      },
    );
  }
}

Future<void> _showBlockchainVerify(BuildContext context, WidgetRef ref) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const AlertDialog(
      title: Text('🔗 Verifying blockchain…'),
      content: SizedBox(
        height: 60,
        child: Center(child: CircularProgressIndicator()),
      ),
    ),
  );

  try {
    final client = ref.read(supabaseClientProvider);
    final votes = await client
        .from('votes')
        .select('id, election_id, candidate_id, voter_hash, created_at, prev_hash, block_hash')
        .order('created_at', ascending: true);

    final result = VoteChainService.verifyChain(
      List<Map<String, dynamic>>.from(votes as List),
    );

    if (context.mounted) Navigator.pop(context);

    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(
          children: [
            Icon(
              result.isValid ? Icons.verified : Icons.warning_amber_rounded,
              color: result.isValid ? Colors.green : Colors.red,
            ),
            const SizedBox(width: 8),
            Text(result.isValid ? 'Chain Intact ✅' : 'Tampering Detected ⚠️'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Total votes: ${result.totalBlocks}'),
            Text('Invalid blocks: ${result.invalidBlocks}'),
            if (!result.isValid) ...[
              const SizedBox(height: 8),
              const Text(
                'The following vote IDs have broken hashes:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              ...result.tamperedBlockIds.map(
                (id) => Text('• $id', style: const TextStyle(fontSize: 12)),
              ),
            ],
            if (result.totalBlocks == 0) ...[
              const SizedBox(height: 8),
              const Text('No votes recorded yet.'),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  } catch (e) {
    if (context.mounted) Navigator.pop(context);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verification error: $e')),
      );
    }
  }
}
