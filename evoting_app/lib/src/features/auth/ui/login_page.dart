import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/auth/user_role_providers.dart';
import '../../../core/auth/auth_controller.dart';
import 'auth_background.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  bool _busy = false;
  bool _useOtp = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  String _friendlyError(Object e) {
    if (e is DemoAuthException) return e.message;
    if (e is AuthException) return e.message;
    return e.toString();
  }

  Future<void> _signInEmail() async {
    setState(() => _busy = true);
    try {
      if (kDemoMode) {
        await ref.read(authControllerProvider).signOut();
        await ref
            .read(demoAuthControllerProvider.notifier)
            .signInWithEmailAndPassword(
              email: _emailCtrl.text.trim(),
              password: _passCtrl.text,
            );

        final user = ref.read(demoAuthUserProvider);
        if (!mounted) return;
        final role = UserRoleX.fromFirestoreValue(user?.role);
        context.go(role == UserRole.admin ? '/admin' : '/home');
      } else {
        final client = ref.read(supabaseClientProvider);
        final email = _emailCtrl.text.trim();
        final password = _passCtrl.text;

        await ref.read(authControllerProvider).prepareForNewLogin();
        await client.auth.signInWithPassword(email: email, password: password);
        
        final user = client.auth.currentUser;
        if (user != null) {
          final profile = await client.from('profiles').select('role').eq('id', user.id).maybeSingle();
          final roleStr = profile?['role'];
          final role = UserRoleX.fromFirestoreValue(roleStr);

          if (role == UserRole.admin) {
            await ref.read(authControllerProvider).signOut();
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Admins must use the Admin Sign In flow.')));
            return;
          }

          if (!mounted) return;
          context.go('/');
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startPhoneOtp() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.isEmpty || !phone.startsWith('+')) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter phone number in E.164 format (e.g. +91...)')));
      return;
    }
    
    setState(() => _busy = true);
    try {
      final client = ref.read(supabaseClientProvider);
      await client.auth.signInWithOtp(phone: phone);
      if (!mounted) return;
      final code = await _askOtp(context);
      if (code != null && code.isNotEmpty) {
        await client.auth.verifyOTP(phone: phone, token: code, type: OtpType.sms);
        if (!mounted) return;
        context.go('/');
      }
    } catch (e) {
       if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askOtp(BuildContext context) async {
    final ctrl = TextEditingController();
    final accent = const Color(0xFF00F2FF);
    
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: const Color(0xFF020617).withOpacity(0.9),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('OTP VERIFICATION', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 16)),
                  const SizedBox(height: 12),
                  const Text('Enter the secure 6-digit code sent to your device.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 12)),
                  const SizedBox(height: 32),
                  _buildField(controller: ctrl, label: 'VERIFICATION CODE', hint: '123456', icon: Icons.message_outlined),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('ABORT', style: TextStyle(color: Colors.white38, fontWeight: FontWeight.w900, fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                          child: const Text('CONFIRM', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                        ),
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

  @override
  Widget build(BuildContext context) {
    final accent = const Color(0xFF00F2FF);
    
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
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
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
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: accent.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Icon(_useOtp ? Icons.phone_android_rounded : Icons.login_rounded, color: accent, size: 28),
                                ),
                                _buildModeToggle(),
                              ],
                            ),
                            const SizedBox(height: 24),
                            Text(
                              _useOtp ? 'SMS PROTOCOL' : 'SIGN IN',
                              style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _useOtp ? 'Multi-Factor OTP Authentication' : 'Secure Voter Portal Access',
                              style: const TextStyle(color: Colors.white38, fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 40),
                            
                            if (!_useOtp) ...[
                              _buildField(controller: _emailCtrl, label: 'EMAIL ADDRESS', hint: 'voter@protocol.io', icon: Icons.email_outlined),
                              const SizedBox(height: 20),
                              _buildField(controller: _passCtrl, label: 'VOTER CREDENTIAL', hint: '••••••••', icon: Icons.lock_outline, isSecret: true),
                            ] else ...[
                              _buildField(controller: _phoneCtrl, label: 'PHONE NUMBER (E.164)', hint: '+91 9999999999', icon: Icons.phone_outlined, keyboardType: TextInputType.phone),
                            ],
                            
                            const SizedBox(height: 40),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(vertical: 18),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  elevation: 10,
                                  shadowColor: accent.withOpacity(0.4),
                                ),
                                onPressed: _busy ? null : (_useOtp ? _startPhoneOtp : _signInEmail),
                                child: _busy 
                                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                                  : Text(_useOtp ? 'REQUEST ACCESS CODE' : 'INITIATE ACCESS', style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 14)),
                              ),
                            ),
                            const SizedBox(height: 32),
                            Center(
                              child: Column(
                                children: [
                                  TextButton(
                                    onPressed: () => context.push('/register'),
                                    child: RichText(
                                      text: TextSpan(
                                        style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.w600),
                                        children: [
                                          const TextSpan(text: "New here? "),
                                          TextSpan(text: 'ENROLL NOW', style: TextStyle(color: accent, fontWeight: FontWeight.w900)),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: () => context.push('/admin-login'),
                                    child: const Text(
                                      'ADMINISTRATOR CONSOLE',
                                      style: TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1),
                                    ),
                                  ),
                                ],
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

  Widget _buildModeToggle() {
    final accent = const Color(0xFF00F2FF);
    return InkWell(
      onTap: () => setState(() => _useOtp = !_useOtp),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(_useOtp ? Icons.email_outlined : Icons.phone_android_rounded, color: accent, size: 14),
            const SizedBox(width: 8),
            Text(
              _useOtp ? 'USE EMAIL' : 'USE OTP',
              style: TextStyle(color: accent, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField({required TextEditingController controller, required String label, required String hint, required IconData icon, bool isSecret = false, TextInputType? keyboardType}) {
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
            keyboardType: keyboardType,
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
