import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/auth/auth_diagnostics.dart';
import '../../../core/services/india_regions_service.dart';
import 'package:go_router/go_router.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_role_providers.dart';
import 'auth_background.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  String? _stateId;
  String? _districtId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final states = IndiaRegionsService.getStates();
    if (states.isNotEmpty) {
      _stateId = states.first.id;
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  String _friendlyError(Object e) {
    if (e is DemoAuthException) return e.message;
    if (e is AuthException) {
      return e.message;
    }
    if (e is PostgrestException) {
      return e.message;
    }
    return e.toString();
  }

  Future<void> _register() async {
    if (_busy) return;
    final stateId = _stateId;
    final districtId = _districtId;
    if (stateId == null || stateId.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('State is required.')));
      return;
    }
    if (districtId == null || districtId.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('District is required.')));
      return;
    }

    setState(() => _busy = true);
    try {
      final authController = ref.read(authControllerProvider);
      // Requirement 2 & 10: Strict session reset before every register/login.
      await authController.prepareForNewLogin();

      if (kDemoMode) {
        await ref
            .read(demoAuthControllerProvider.notifier)
            .createUserWithEmailAndPassword(
              email: _emailCtrl.text.trim(),
              password: _passCtrl.text,
              displayName: _nameCtrl.text,
            );
      } else {
        final client = ref.read(supabaseClientProvider);
        final authResponse = await client.auth.signUp(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text,
          data: {
            'name': _nameCtrl.text.trim(),
          },
        );

        final user = authResponse.user;
        if (user != null) {
          final state = IndiaRegionsService.getStateById(stateId);
          final district = state?.districts.firstWhere(
            (d) => d.id == districtId,
            orElse: () => state.districts.first,
          );

          // Update profile table
          await client.from('profiles').update({
            'name': _nameCtrl.text.trim(),
            'state_id': stateId,
            'district_id': districtId,
            'role': AppRoles.voter,
            'is_verified': false,
          }).eq('id', user.id);
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account created successfully.')),
      );
      // Let GoRouter redirect the signed-in user.
      context.go('/home');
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
    final states = IndiaRegionsService.getStates();
    final state = _stateId == null
        ? null
        : IndiaRegionsService.getStateById(_stateId!);
    final districts = state?.districts ?? const [];
    final theme = Theme.of(context);

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Register'),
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
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full name (optional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: states.any((s) => s.id == _stateId)
                        ? _stateId
                        : null,
                    decoration: const InputDecoration(labelText: 'State'),
                    items: states
                        .map(
                          (s) => DropdownMenuItem<String>(
                            value: s.id,
                            child: Text(s.name),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: _busy
                        ? null
                        : (v) {
                            setState(() {
                              _stateId = v;
                              _districtId = null;
                            });
                          },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: districts.any((d) => d.id == _districtId)
                        ? _districtId
                        : null,
                    decoration: const InputDecoration(labelText: 'District'),
                    items: districts
                        .map(
                          (d) => DropdownMenuItem<String>(
                            value: d.id,
                            child: Text(d.name),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: _busy || state == null
                        ? null
                        : (v) => setState(() => _districtId = v),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _register,
                    child: _busy
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Create account'),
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
