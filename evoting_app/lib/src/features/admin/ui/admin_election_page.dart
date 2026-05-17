import 'dart:ui';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/supabase/supabase_providers.dart';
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
        SnackBar(
          content: Text('Election status set to "$status".'),
          backgroundColor: const Color(0xFFBC00FF),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.redAccent,
        ),
      );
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
          backgroundColor: const Color(0xFFBC00FF),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'ELECTION CONTROL',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: AdminBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: kDemoMode
                  ? _DemoAdminElection(electionId: electionId, parent: this)
                  : StreamBuilder<List<Map<String, dynamic>>>(
                      stream: ref
                          .read(supabaseClientProvider)
                          .from('elections')
                          .stream(primaryKey: ['id'])
                          .eq('id', electionId),
                      builder: (context, snap) {
                        if (snap.hasError) {
                          return Center(
                            child: Text(
                              'Error: ${snap.error}',
                              style: const TextStyle(color: Colors.white),
                            ),
                          );
                        }
                        if (!snap.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: Color(0xFFBC00FF),
                            ),
                          );
                        }

                        if (snap.data!.isEmpty) {
                          return const Center(
                            child: Text(
                              'Election not found',
                              style: TextStyle(color: Colors.white),
                            ),
                          );
                        }
                        
                        final data = snap.data!.first;
                        final title = (data['title'] as String?) ?? 'Untitled';
                        final desc = data['description'] as String?;
                        final district = data['district'] as String?;
                        final rawStatus = data['status'] as String?;
                        final status = (rawStatus == null || rawStatus.isEmpty)
                            ? 'draft'
                            : rawStatus;
                        final isEnabled =
                            (data['is_active'] as bool?) ??
                            (data['is_enabled'] as bool?) ??
                            true;

                        final startsStr = data['start_time'] ?? data['start_date'];
                        final endsStr = data['end_time'] ?? data['end_date'];
                        
                        final starts = startsStr != null ? DateTime.parse(startsStr) : null;
                        final ends = endsStr != null ? DateTime.parse(endsStr) : null;

                        return _buildDashboard(
                          context,
                          ref,
                          title: title,
                          desc: desc,
                          district: district,
                          status: status,
                          isEnabled: isEnabled,
                          starts: starts,
                          ends: ends,
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDashboard(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String? desc,
    required String? district,
    required String status,
    required bool isEnabled,
    required DateTime? starts,
    required DateTime? ends,
  }) {
    final accent = const Color(0xFFBC00FF);
    final activeColor = const Color(0xFF00FFCC);
    final errorColor = const Color(0xFFFF0055);
    final warningColor = const Color(0xFFFFB300);

    final statusColor = status == 'active' 
        ? activeColor 
        : status == 'ended' 
            ? errorColor 
            : warningColor;
            
    final (statusLabel, statusIcon) = switch (status) {
      'active' => ('LIVE', Icons.sensors),
      'ended' => ('CONCLUDED', Icons.gavel),
      _ => ('DRAFT', Icons.edit_note),
    };

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      physics: const BouncingScrollPhysics(),
      children: [
        // Header Card
        ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: Colors.white.withOpacity(0.12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: statusColor.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(statusIcon, color: statusColor, size: 14),
                            const SizedBox(width: 6),
                            Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isEnabled
                              ? activeColor.withOpacity(0.1)
                              : Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isEnabled
                                ? activeColor.withOpacity(0.2)
                                : Colors.white.withOpacity(0.1),
                          ),
                        ),
                        child: Text(
                          isEnabled ? 'ENABLED' : 'DISABLED',
                          style: TextStyle(
                            color: isEnabled ? activeColor : Colors.white54,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      height: 1.2,
                    ),
                  ),
                  if (district != null && district.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: Colors.white54,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          district.trim(),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (starts != null || ends != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.access_time,
                          color: Colors.white54,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${starts == null ? "" : _fmtDate(starts)}'
                            '${starts != null && ends != null ? " → " : ""}'
                            '${ends == null ? "" : _fmtDate(ends)}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (desc != null && desc.trim().isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Divider(color: Colors.white12),
                    const SizedBox(height: 16),
                    Text(
                      desc,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        
        const SizedBox(height: 32),
        const Padding(
          padding: EdgeInsets.only(left: 8, bottom: 16),
          child: Text(
            'ELECTION OPERATIONS',
            style: TextStyle(
              color: Colors.white38,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.0,
            ),
          ),
        ),
        
        // Operations
        _buildActionCard(
          title: 'Edit Configuration',
          subtitle: 'Modify title, description, and timeline',
          icon: Icons.edit_outlined,
          color: accent,
          onTap: () => context.push('/admin/elections/$electionId/edit'),
        ),
        
        _buildActionCard(
          title: 'Manage Candidates',
          subtitle: 'Add, remove, or edit candidates',
          icon: Icons.people_outline,
          color: const Color(0xFF00E5FF),
          onTap: () => context.push('/admin/elections/$electionId/candidates'),
        ),
        
        _buildActionCard(
          title: status == 'draft'
              ? 'Activate Election'
              : status == 'active'
                  ? 'End Election'
                  : 'Election Concluded',
          subtitle: status == 'draft'
              ? 'Make this election live for voting'
              : status == 'active'
                  ? 'Stop accepting new votes'
                  : 'This election has ended',
          icon: status == 'draft'
              ? Icons.play_circle_outline
              : status == 'active'
                  ? Icons.stop_circle_outlined
                  : Icons.check_circle_outline,
          color: status == 'draft'
              ? activeColor
              : status == 'active'
                  ? errorColor
                  : Colors.white38,
          onTap: status == 'draft'
              ? () => _setStatus(context, ref, status: 'active')
              : status == 'active'
                  ? () => _setStatus(context, ref, status: 'ended')
                  : null,
        ),
        
        _buildActionCard(
          title: isEnabled ? 'Deactivate Election' : 'Activate Election (Enable)',
          subtitle: isEnabled ? 'Hide this election from voters' : 'Show this election to voters',
          icon: isEnabled ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          color: isEnabled ? warningColor : activeColor,
          onTap: () => _setEnabled(context, ref, isEnabled: !isEnabled),
        ),
        
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.only(left: 8, bottom: 16),
          child: Text(
            'POST-ELECTION',
            style: TextStyle(
              color: Colors.white38,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.0,
            ),
          ),
        ),
        
        _buildActionCard(
          title: 'View Results',
          subtitle: 'Analyze voting statistics and outcomes',
          icon: Icons.bar_chart,
          color: const Color(0xFFE040FB),
          onTap: status == 'ended'
              ? () => context.push('/elections/$electionId/results')
              : null,
        ),
        
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback? onTap,
  }) {
    final isDisabled = onTap == null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDisabled
                ? Colors.white.withOpacity(0.02)
                : color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDisabled
                  ? Colors.white.withOpacity(0.05)
                  : color.withOpacity(0.3),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDisabled
                      ? Colors.white.withOpacity(0.05)
                      : color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  icon,
                  color: isDisabled ? Colors.white24 : color,
                  size: 28,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: isDisabled ? Colors.white38 : Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: isDisabled ? Colors.white24 : Colors.white60,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: isDisabled ? Colors.transparent : Colors.white38,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoAdminElection extends ConsumerWidget {
  const _DemoAdminElection({required this.electionId, required this.parent});

  final String electionId;
  final AdminElectionPage parent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final election = ref.watch(demoElectionProvider(electionId));
    if (election == null) {
      return const Center(
        child: Text(
          'Election not found',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    return parent._buildDashboard(
      context,
      ref,
      title: election.name,
      desc: election.description,
      district: null,
      status: election.status,
      isEnabled: true,
      starts: null,
      ends: null,
    );
  }
}

String _fmtDate(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}
