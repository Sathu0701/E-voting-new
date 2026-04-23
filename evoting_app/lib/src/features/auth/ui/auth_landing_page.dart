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
      appBar: AppBar(title: const Text('Welcome')),
      body: AuthBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'E‑Voting',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    kDemoMode ? 'Demo mode' : 'Firebase mode',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () async {
                      ScaffoldMessenger.of(context).clearSnackBars();
                      await ref.read(authControllerProvider).signOut();
                      if (context.mounted) context.push('/admin-login');
                    },
                    child: const Text('Admin login'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: () async {
                      ScaffoldMessenger.of(context).clearSnackBars();
                      await ref.read(authControllerProvider).signOut();
                      if (!context.mounted) return;
                      // Demo mode doesn't support phone OTP; route to email login.
                      context.push(kDemoMode ? '/login' : '/voter-login');
                    },
                    child: const Text('Voter login'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () async {
                      ScaffoldMessenger.of(context).clearSnackBars();
                      await ref.read(authControllerProvider).signOut();
                      if (!context.mounted) return;
                      // Demo mode uses email/password registration.
                      context.push(kDemoMode ? '/register' : '/voter-register');
                    },
                    child: const Text('Register (new voter)'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => context.push('/auth/debug'),
                    child: const Text('Open auth debug panel'),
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
