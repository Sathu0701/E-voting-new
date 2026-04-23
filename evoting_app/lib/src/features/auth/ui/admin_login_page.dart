import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/auth/user_role_providers.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/supabase/supabase_providers.dart';
import 'auth_background.dart';

class AdminLoginPage extends ConsumerStatefulWidget {
  const AdminLoginPage({super.key});

  @override
  ConsumerState<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends ConsumerState<AdminLoginPage> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
    });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  String _friendlyError(Object e) {
    if (e is DemoAuthException) return e.message;
    if (e is AuthException) return e.message;
    return e.toString();
  }

  Future<void> _signInAdmin() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final authController = ref.read(authControllerProvider);
      await authController.prepareForNewLogin();

      if (kDemoMode) {
        await ref
            .read(demoAuthControllerProvider.notifier)
            .signInWithEmailAndPassword(
              email: _emailCtrl.text.trim(),
              password: _passCtrl.text,
            );

        final user = ref.read(demoAuthUserProvider);
        final role = UserRoleX.fromFirestoreValue(user?.role);

        if (user == null || role != UserRole.admin) {
          await authController.signOut();
          throw StateError('This account is not an admin.');
        }

        if (!mounted) return;
        context.go('/admin');
      } else {
        final client = ref.read(supabaseClientProvider);
        final email = _emailCtrl.text.trim();
        final password = _passCtrl.text;

        final res = await client.auth.signInWithPassword(
          email: email,
          password: password,
        );
        
        final user = res.user;
        if (user == null) {
          throw StateError('Not signed in');
        }

        // Check role in profiles table
        final profile = await client
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .maybeSingle();

        if (profile == null) {
          await authController.signOut();
          throw StateError('Profile not found.');
        }
        
        final role = UserRoleX.fromFirestoreValue(profile['role']);
        if (role != UserRole.admin) {
          await authController.signOut();
          throw StateError('This account is not an admin.');
        }

        if (!mounted) return;
        context.go('/admin');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Admin sign in'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        forceMaterialTransparency: true,
      ),
      body: AuthBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                elevation: 8,
                color: theme.colorScheme.surface.withAlpha(240),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(32),
                  children: [
                    const Text('Admin access only.'),
                    if (kDemoMode)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('Demo admin: admin@gmail.com / admin123'),
                      ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Admin email'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : _signInAdmin,
                      child: _busy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(),
                            )
                          : const Text('Sign in as admin'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
