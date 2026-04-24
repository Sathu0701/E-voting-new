import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/auth/auth_controller.dart';
import 'auth_background.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/blockchain/vote_chain_service.dart';

class AuthLandingPage extends ConsumerWidget {
  const AuthLandingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      body: AuthBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 32),
                  const Text(
                    'Voter Helpline',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Secure E-Voting System',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 48),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    children: [
                      _DashboardCard(
                        title: 'Voter Login',
                        icon: Icons.how_to_vote,
                        color: Colors.teal.shade400,
                        onTap: () async {
                          ScaffoldMessenger.of(context).clearSnackBars();
                          await ref.read(authControllerProvider).signOut();
                          if (!context.mounted) return;
                          final path = kDemoMode ? '/login' : '/voter-login';
                          context.push(path);
                        },
                      ),
                      _DashboardCard(
                        title: 'Register',
                        icon: Icons.person_add_alt_1,
                        color: Colors.orange.shade400,
                        onTap: () async {
                          ScaffoldMessenger.of(context).clearSnackBars();
                          await ref.read(authControllerProvider).signOut();
                          if (!context.mounted) return;
                          final path = kDemoMode ? '/register' : '/voter-register';
                          context.push(path);
                        },
                      ),
                      _DashboardCard(
                        title: 'Admin Panel',
                        icon: Icons.admin_panel_settings,
                        color: Colors.deepPurple.shade300,
                        onTap: () async {
                          ScaffoldMessenger.of(context).clearSnackBars();
                          await ref.read(authControllerProvider).signOut();
                          if (context.mounted) {
                            context.push('/admin-login');
                          }
                        },
                      ),
                      _DashboardCard(
                        title: 'Verify Vote',
                        icon: Icons.verified_user,
                        color: Colors.pink.shade300,
                        onTap: () => _showVerifyVoteDialog(context, ref),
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

  void _showVerifyVoteDialog(BuildContext context, WidgetRef ref) {
    final receiptCtrl = TextEditingController();
    final secretCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Verify Your Vote'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Enter your Receipt ID and Secret to verify your vote is in the blockchain.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: receiptCtrl,
              decoration: const InputDecoration(
                labelText: 'Receipt ID',
                hintText: 'e.g. ab12...78',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: secretCtrl,
              decoration: const InputDecoration(
                labelText: 'Voter Secret',
                hintText: 'e.g. 123456',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final receipt = receiptCtrl.text.trim();
              final secret = secretCtrl.text.trim();

              if (receipt.isEmpty || secret.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please fill both fields')),
                );
                return;
              }

              // Verification Logic
              try {
                final client = ref.read(supabaseClientProvider);
                // Search for the vote with this block_hash (Receipt ID)
                final res = await client
                    .from('votes')
                    .select('voter_hash, election_id, candidate_id, receipt_hash')
                    .eq('block_hash', receipt)
                    .maybeSingle();

                if (!context.mounted) return;
                Navigator.pop(ctx);

                if (res == null) {
                  _showResult(context, false, 'Receipt ID not found in blockchain.');
                  return;
                }

                // Compute hash with secret and compare
                final computed = VoteChainService.computeReceiptHash(
                  voterId: res['voter_hash'],
                  electionId: res['election_id'],
                  candidateId: res['candidate_id'],
                  secret: secret,
                );

                if (computed == res['receipt_hash']) {
                  _showResult(context, true, 'Your vote is verified and counted! ✅');
                } else {
                  _showResult(context, false, 'Invalid secret for this receipt.');
                }
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
            },
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }

  void _showResult(BuildContext context, bool success, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(success ? 'Success' : 'Failed'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 6,
      color: color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white24,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 40, color: Colors.white),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
