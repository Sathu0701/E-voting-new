import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/auth/auth_controller.dart';
import 'auth_background.dart';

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
                        title: 'Help',
                        icon: Icons.help_outline,
                        color: Colors.pink.shade300,
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Help section coming soon!')),
                          );
                        },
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
