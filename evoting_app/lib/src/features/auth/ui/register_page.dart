import 'dart:ui';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/supabase/supabase_providers.dart';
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
    if (e is AuthException) return e.message;
    if (e is PostgrestException) return e.message;
    return e.toString();
  }

  Future<void> _register() async {
    if (_busy) return;
    final stateId = _stateId;
    final districtId = _districtId;
    if (stateId == null || stateId.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('State is required.')));
      return;
    }
    if (districtId == null || districtId.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('District is required.')));
      return;
    }

    setState(() => _busy = true);
    try {
      final authController = ref.read(authControllerProvider);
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
          data: {'name': _nameCtrl.text.trim()},
        );

        final user = authResponse.user;
        if (user != null) {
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Account created successfully.')));
      context.go('/home');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_friendlyError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final states = IndiaRegionsService.getStates();
    final state = _stateId == null ? null : IndiaRegionsService.getStateById(_stateId!);
    final districts = state?.districts ?? const [];
    final accent = const Color(0xFFFFB800);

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
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1000),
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
                          border: Border.all(color: Colors.white.withOpacity(0.1)),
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
                              child: Icon(Icons.person_add_rounded, color: accent, size: 28),
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'ENROLLMENT',
                              style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2),
                            ),
                            const SizedBox(height: 8),
                            const Text('Identity & Location Verification', style: TextStyle(color: Colors.white38, fontSize: 13, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 40),
                            
                            _buildSectionTitle('ACCOUNT IDENTITY'),
                            const SizedBox(height: 20),
                            _buildField(controller: _nameCtrl, label: 'FULL LEGAL NAME', hint: 'John Doe', icon: Icons.person_outline),
                            const SizedBox(height: 20),
                            _buildField(controller: _emailCtrl, label: 'EMAIL ADDRESS', hint: 'voter@protocol.io', icon: Icons.email_outlined),
                            const SizedBox(height: 20),
                            _buildField(controller: _passCtrl, label: 'VOTER SECRET', hint: '••••••••', icon: Icons.lock_outline, isSecret: true),
                            
                            const SizedBox(height: 40),
                            _buildSectionTitle('GEOGRAPHIC ASSIGNMENT'),
                            const SizedBox(height: 20),
                            _buildDropdown(
                              label: 'STATE / REGION',
                              value: states.any((s) => s.id == _stateId) ? _stateId : null,
                              items: states.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name, style: const TextStyle(fontSize: 14)))).toList(),
                              onChanged: (v) => setState(() { _stateId = v; _districtId = null; }),
                            ),
                            const SizedBox(height: 20),
                            _buildDropdown(
                              label: 'DISTRICT / CONSTITUENCY',
                              value: districts.any((d) => d.id == _districtId) ? _districtId : null,
                              items: districts.map((d) => DropdownMenuItem(value: d.id, child: Text(d.name, style: const TextStyle(fontSize: 14)))).toList(),
                              onChanged: (v) => setState(() => _districtId = v),
                              enabled: state != null,
                            ),
                            
                            const SizedBox(height: 48),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(vertical: 20),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  elevation: 10,
                                  shadowColor: accent.withOpacity(0.4),
                                ),
                                onPressed: _busy ? null : _register,
                                child: _busy 
                                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                                  : const Text('CREATE VOTER IDENTITY', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 14)),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Center(
                              child: TextButton(
                                onPressed: () => context.pop(),
                                child: RichText(
                                  text: TextSpan(
                                    style: const TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.w600),
                                    children: [
                                      const TextSpan(text: "Existing account? "),
                                      TextSpan(text: 'SIGN IN', style: TextStyle(color: accent, fontWeight: FontWeight.w900)),
                                    ],
                                  ),
                                ),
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

  Widget _buildSectionTitle(String title) {
    return Text(title, style: const TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 2));
  }

  Widget _buildField({required TextEditingController controller, required String label, required String hint, required IconData icon, bool isSecret = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.03),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: TextField(
            controller: controller,
            obscureText: isSecret,
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: Colors.white24, size: 18),
              hintText: hint,
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.1), fontSize: 13),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              border: InputBorder.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown({required String label, required String? value, required List<DropdownMenuItem<String>> items, required ValueChanged<String?> onChanged, bool enabled = true}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.03),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              items: items,
              onChanged: enabled ? onChanged : null,
              dropdownColor: const Color(0xFF1E293B),
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
              icon: const Icon(Icons.expand_more_rounded, color: Colors.white38),
              isExpanded: true,
              hint: const Text('Select Location...', style: TextStyle(color: Colors.white24, fontSize: 13)),
            ),
          ),
        ),
      ],
    );
  }
}
