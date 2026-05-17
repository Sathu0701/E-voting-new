import 'dart:ui';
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

        final res = await client.auth.signInWithPassword(email: email, password: password);
        final user = res.user;
        if (user == null) throw StateError('Not signed in');

        final profile = await client.from('profiles').select('role').eq('id', user.id).maybeSingle();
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = const Color(0xFFBC00FF);
    
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: AuthBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 450),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutQuart,
                  builder: (context, value, child) {
                    return Opacity(
                      opacity: value,
                      child: Transform.translate(
                        offset: Offset(0, 30 * (1 - value)),
                        child: child,
                      ),
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                      child: Container(
                        padding: const EdgeInsets.all(40),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(color: Colors.white.withOpacity(0.12)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: accent.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(Icons.security_rounded, color: accent, size: 28),
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'ADMIN CONSOLE',
                              style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2),
                            ),
                            const SizedBox(height: 8),
                            const Text('Elevated Privileges Required', style: TextStyle(color: Colors.white38, fontSize: 13, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 40),
                            
                            _buildField(controller: _emailCtrl, label: 'ADMINISTRATOR IDENTITY', hint: 'admin@protocol.io', icon: Icons.badge_outlined),
                            const SizedBox(height: 20),
                            _buildField(controller: _passCtrl, label: 'RSA ACCESS KEY', hint: '••••••••', icon: Icons.vpn_key_outlined, isSecret: true),
                            
                            const SizedBox(height: 40),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 18),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  elevation: 10,
                                  shadowColor: accent.withOpacity(0.4),
                                ),
                                onPressed: _busy ? null : _signInAdmin,
                                child: _busy 
                                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Text('AUTHORIZE SESSION', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 14)),
                              ),
                            ),
                            const SizedBox(height: 32),
                            const Center(
                              child: Text(
                                'SECURE CRYPTOGRAPHIC ENCLAVE',
                                style: TextStyle(color: Colors.white10, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.5),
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
        ),
      ),
    );
  }

  Widget _buildField({required TextEditingController controller, required String label, required String hint, required IconData icon, bool isSecret = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.03),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: TextField(
            controller: controller,
            obscureText: isSecret,
            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: Colors.white24, size: 20),
              hintText: hint,
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.1), fontSize: 14),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              border: InputBorder.none,
            ),
          ),
        ),
      ],
    );
  }
}
