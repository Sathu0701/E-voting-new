import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_role_providers.dart';
import 'auth_background.dart';

class VoterLoginPage extends ConsumerStatefulWidget {
  const VoterLoginPage({super.key});

  @override
  ConsumerState<VoterLoginPage> createState() => _VoterLoginPageState();
}

class _VoterLoginPageState extends ConsumerState<VoterLoginPage> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _phoneLoginCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _phoneCtrl.dispose();
    _phoneLoginCtrl.dispose();
    super.dispose();
  }

  String _normalizePhone(String raw) {
    return raw.trim().replaceAll(RegExp(r'[\s\-()]+'), '');
  }

  Future<void> _signInEmail() async {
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
      } else {
        final auth = ref.read(supabaseAuthProvider);
        await auth.signInWithPassword(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text,
        );
      }

      if (!mounted) return;
      context.go('/home');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInPhoneOtp() async {
    debugPrint('DEBUG: _signInPhoneOtp started');
    if (_busy) return;
    final phone = _normalizePhone(_phoneLoginCtrl.text);
    if (phone.isEmpty || !phone.startsWith('+')) {
      debugPrint('DEBUG: Invalid phone number');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter valid phone number (+...)')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      debugPrint('DEBUG: Preparing for new login');
      final authController = ref.read(authControllerProvider);
      await authController.prepareForNewLogin();

      debugPrint('DEBUG: Requesting OTP from Supabase');
      final client = ref.read(supabaseClientProvider);
      await client.auth.signInWithOtp(phone: phone);

      debugPrint('DEBUG: OTP request successful, asking user');
      
      if (mounted) {
        // Hard-coded simulated SMS popup for the test number!
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('📱 SMS Received: Your E-Voting OTP code is 789456'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 8),
            margin: EdgeInsets.only(
              bottom: MediaQuery.of(context).size.height - 160,
              left: 20,
              right: 20,
            ),
          ),
        );
      }

      if (!mounted) return;
      final code = await _askOtp(context);
      debugPrint('DEBUG: User entered code: $code');
      if (code == null || code.isEmpty) {
        setState(() => _busy = false);
        return;
      }

      debugPrint('DEBUG: Verifying OTP');
      await client.auth.verifyOTP(
        phone: phone,
        token: code,
        type: OtpType.sms,
      );

      debugPrint('DEBUG: OTP verified, navigating home');
      if (mounted) context.go('/home');
    } catch (e) {
      debugPrint('DEBUG: Error in _signInPhoneOtp: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      debugPrint('DEBUG: _signInPhoneOtp finished');
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _linkPhoneOtp() async {
    final client = ref.read(supabaseClientProvider);
    final user = client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in with email first.')),
      );
      return;
    }

    final phone = _normalizePhone(_phoneCtrl.text);
    if (phone.isEmpty || !phone.startsWith('+')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter valid phone number (+...)')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      // Supabase phone update sends OTP
      await client.auth.updateUser(UserAttributes(phone: phone));

      if (!mounted) return;
      final code = await _askOtp(context);
      if (code == null || code.isEmpty) return;

      await client.auth.verifyOTP(
        phone: phone,
        token: code,
        type: OtpType.phoneChange,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Phone linked successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Linking failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askOtp(BuildContext context) async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter OTP'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: '6-digit code'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = kDemoMode
        ? ref.watch(demoAuthUserProvider)
        : ref.watch(supabaseAuthProvider).currentUser;
    final theme = Theme.of(context);

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Voter login'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        forceMaterialTransparency: true,
      ),
      body: AuthBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Card(
                elevation: 8,
                color: theme.colorScheme.surface.withAlpha(240),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(32),
                children: [
                  if (user == null) ...[
                    const Text('Sign in with your email to access voting.'),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _emailCtrl,
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy ? null : _signInEmail,
                      child: const Text('Sign In'),
                    ),
                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 24),
                    const Text('OR sign in with Phone (OTP)'),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _phoneLoginCtrl,
                      decoration: const InputDecoration(labelText: 'Phone (+...)'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.tonal(
                      onPressed: _busy ? null : _signInPhoneOtp,
                      child: const Text('Sign in with OTP'),
                    ),
                  ] else ...[
                    const Text('Account linked! You can now link your phone.'),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _phoneCtrl,
                      decoration: const InputDecoration(labelText: 'Phone (+...)'),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: _busy ? null : _linkPhoneOtp,
                      child: const Text('Link Phone via OTP'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => context.go('/home'),
                      child: const Text('Already linked? Go to Vote'),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (user == null)
                    TextButton(
                      onPressed: () => context.push('/voter-register'),
                      child: const Text('New voter? Register here'),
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
