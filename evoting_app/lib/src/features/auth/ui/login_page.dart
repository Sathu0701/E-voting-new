import 'dart:async';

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
          // Check role in profiles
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startPhoneOtp() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.isEmpty || !phone.startsWith('+')) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter phone number in E.164 format.')));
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
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter OTP'),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Verify')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Sign in'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: AuthBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Welcome', style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                  const SizedBox(height: 8),
                  TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _busy ? null : _signInEmail, child: _busy ? const CircularProgressIndicator() : const Text('Sign in with email')),
                  const SizedBox(height: 8),
                  TextButton(onPressed: () => context.push('/register'), child: const Text('Create an account')),
                  TextButton(onPressed: () => context.push('/admin-login'), child: const Text('Admin sign in')),
                  if (!kDemoMode) ...[
                    const SizedBox(height: 24),
                    TextField(
                      controller: _phoneCtrl,
                      decoration: const InputDecoration(labelText: 'Phone OTP'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _busy ? null : _startPhoneOtp,
                      child: const Text('Sign in with Phone (OTP)'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
