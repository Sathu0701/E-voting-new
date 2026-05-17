import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/blockchain/vote_chain_service.dart';

class AuthLandingPage extends ConsumerStatefulWidget {
  const AuthLandingPage({super.key});

  @override
  ConsumerState<AuthLandingPage> createState() => _AuthLandingPageState();
}

class _AuthLandingPageState extends ConsumerState<AuthLandingPage> with SingleTickerProviderStateMixin {
  late AnimationController _bgController;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(vsync: this, duration: const Duration(seconds: 15))..repeat();
  }

  @override
  void dispose() {
    _bgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      body: Stack(
        children: [
          _buildAnimatedBackground(),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 60),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 20,
                      crossAxisSpacing: 20,
                      children: [
                        _DashboardCard(
                          title: 'VOTER LOGIN',
                          icon: Icons.how_to_vote_rounded,
                          color: const Color(0xFF00F2FF),
                          delay: 0.1,
                          onTap: () async {
                            await ref.read(authControllerProvider).signOut();
                            if (!context.mounted) return;
                            context.push(kDemoMode ? '/login' : '/voter-login');
                          },
                        ),
                        _DashboardCard(
                          title: 'REGISTER',
                          icon: Icons.person_add_rounded,
                          color: const Color(0xFFFFB800),
                          delay: 0.2,
                          onTap: () async {
                            await ref.read(authControllerProvider).signOut();
                            if (!context.mounted) return;
                            context.push(kDemoMode ? '/register' : '/voter-register');
                          },
                        ),
                        _DashboardCard(
                          title: 'ADMIN PANEL',
                          icon: Icons.admin_panel_settings_rounded,
                          color: const Color(0xFFBC00FF),
                          delay: 0.3,
                          onTap: () async {
                            await ref.read(authControllerProvider).signOut();
                            if (context.mounted) context.push('/admin-login');
                          },
                        ),
                        _DashboardCard(
                          title: 'VERIFY VOTE',
                          icon: Icons.shield_rounded,
                          color: const Color(0xFF00FF85),
                          delay: 0.4,
                          onTap: () => _showVerifyVoteDialog(context, ref),
                        ),
                      ],
                    ),
                    const SizedBox(height: 80),
                    _buildFooter(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedBackground() {
    return AnimatedBuilder(
      animation: _bgController,
      builder: (context, child) {
        return Stack(
          children: [
            // Dark Gradient Base
            Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 1.5,
                  colors: [Color(0xFF0F172A), Color(0xFF020617)],
                ),
              ),
            ),
            // Moving Orbs using Gradients for performance
            _buildOrb(
              top: 100 + (50 * _bgController.value),
              left: 50 + (100 * (1 - _bgController.value)),
              color: const Color(0xFF00F2FF).withOpacity(0.12),
              size: 250,
            ),
            _buildOrb(
              bottom: 150 + (80 * _bgController.value),
              right: 30 + (120 * _bgController.value),
              color: const Color(0xFFBC00FF).withOpacity(0.12),
              size: 350,
            ),
          ],
        );
      },
    );
  }

  Widget _buildOrb({double? top, double? left, double? right, double? bottom, required Color color, required double size}) {
    return Positioned(
      top: top, left: left, right: right, bottom: bottom,
      child: Container(
        width: size, height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withOpacity(0)],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1000),
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - value)),
            child: Column(
              children: [
                const Text(
                  'VOTER HELPLINE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  height: 2,
                  width: 40,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF00F2FF), Color(0xFFBC00FF)]),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'SECURE DECENTRALIZED VOTING PROTOCOL',
                  style: TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 2),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFooter() {
    return Column(
      children: [
        const Icon(Icons.fingerprint_rounded, color: Colors.white10, size: 40),
        const SizedBox(height: 16),
        const Text(
          'ENCRYPTED END-TO-END\nBLOCKCHAIN ENABLED',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white10, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 2),
        ),
      ],
    );
  }

  void _showVerifyVoteDialog(BuildContext context, WidgetRef ref) {
    final receiptCtrl = TextEditingController();
    final secretCtrl = TextEditingController();
    final accent = const Color(0xFF00F2FF);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: const Color(0xFF020617).withOpacity(0.85),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: Colors.white.withOpacity(0.12)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 40, spreadRadius: 10),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: accent.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                        child: Icon(Icons.security_rounded, color: accent, size: 22),
                      ),
                      const SizedBox(width: 14),
                      const Text('BLOCKCHAIN VERIFY', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1.5)),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Authenticate your transaction against the distributed ledger using your private credentials.',
                    style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.6, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 32),
                  _buildGlassField(controller: receiptCtrl, label: 'ENCRYPTED RECEIPT ID', hint: 'HASH: 0xab12...'),
                  const SizedBox(height: 20),
                  _buildGlassField(controller: secretCtrl, label: 'PRIVATE VOTER SECRET', hint: '••••••', isSecret: true),
                  const SizedBox(height: 40),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: TextButton.styleFrom(foregroundColor: Colors.white70),
                        child: const Text('ABORT', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1)),
                      ),
                      const SizedBox(width: 20),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.black,
                          elevation: 10,
                          shadowColor: accent.withOpacity(0.4),
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () async {
                          final receipt = receiptCtrl.text.trim();
                          final secret = secretCtrl.text.trim();
                          if (receipt.isEmpty || secret.isEmpty) return;

                          try {
                            if (kDemoMode || !kSupabaseConfigured) {
                              await Future.delayed(const Duration(milliseconds: 800));
                              if (!context.mounted) return;
                              Navigator.pop(ctx);
                              if (receipt == 'demo-id') {
                                _showResult(context, true, 'Integrity Check Passed. Vote confirmed on node.', receipt, 'VOTER-HASH-DEMO');
                              } else {
                                _showResult(context, false, 'Node rejection: Receipt hash not found.', receipt, 'N/A');
                              }
                              return;
                            }

                            final client = ref.read(supabaseClientProvider);
                            final res = await client.from('votes').select('voter_hash, election_id, candidate_id, receipt_hash').eq('block_hash', receipt).maybeSingle();
                            if (!context.mounted) return;
                            Navigator.pop(ctx);

                            if (res == null) {
                              _showResult(context, false, 'Distributed ledger entry not found.', receipt, 'UNKNOWN');
                              return;
                            }

                            final computed = VoteChainService.computeReceiptHash(
                              voterId: res['voter_hash'],
                              electionId: res['election_id'],
                              candidateId: res['candidate_id'],
                              secret: secret,
                            );

                            if (computed == res['receipt_hash']) {
                              _showResult(context, true, 'Cryptographic proof confirmed. Your vote is immutable.', receipt, res['voter_hash']);
                            } else {
                              _showResult(context, false, 'Secret-to-Hash mismatch detected.', receipt, res['voter_hash']);
                            }
                          } catch (e) {
                            if (!context.mounted) return;
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Blockchain Error: $e')));
                          }
                        },
                        child: const Text('VERIFY NODE', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGlassField({required TextEditingController controller, required String label, required String hint, bool isSecret = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.03),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: TextField(
            controller: controller,
            obscureText: isSecret,
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 1),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.15), fontSize: 13),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              border: InputBorder.none,
            ),
          ),
        ),
      ],
    );
  }

  void _showResult(BuildContext context, bool success, String message, String receipt, String voterHash) {
    final accent = success ? const Color(0xFF00FF85) : Colors.redAccent;
    
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: const Color(0xFF020617).withOpacity(0.9),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: accent.withOpacity(0.3)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: accent.withOpacity(0.1), shape: BoxShape.circle),
                    child: Icon(success ? Icons.verified_user_rounded : Icons.gpp_bad_rounded, color: accent, size: 40),
                  ),
                  const SizedBox(height: 20),
                  Text(success ? 'IDENTITY VERIFIED' : 'VERIFICATION FAILED', style: TextStyle(color: accent, fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 16)),
                  const SizedBox(height: 12),
                  Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.5)),
                  
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.3), borderRadius: BorderRadius.circular(16)),
                    child: Column(
                      children: [
                        _buildProofRow('BLOCK HASH', receipt.substring(0, receipt.length > 15 ? 15 : receipt.length) + '...'),
                        const SizedBox(height: 12),
                        _buildProofRow('VOTER PROOF', voterHash.substring(0, voterHash.length > 15 ? 15 : voterHash.length) + '...'),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      style: TextButton.styleFrom(backgroundColor: Colors.white.withOpacity(0.05), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('DISMISS PROTOCOL', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProofRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Colors.white24, fontSize: 9, fontWeight: FontWeight.w900)),
        Text(value, style: const TextStyle(color: const Color(0xFF00F2FF), fontSize: 10, fontWeight: FontWeight.w700, fontFamily: 'monospace')),
      ],
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    required this.delay,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final double delay;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: (800 + (delay * 1000)).toInt()),
      curve: Curves.easeOutQuart,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.scale(
            scale: 0.8 + (0.2 * value),
            child: child,
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(color: color.withOpacity(0.05), blurRadius: 15, spreadRadius: -5),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: color.withOpacity(0.15)),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  splashColor: color.withOpacity(0.1),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.08),
                            shape: BoxShape.circle,
                            border: Border.all(color: color.withOpacity(0.1)),
                          ),
                          child: Icon(icon, size: 32, color: color),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
