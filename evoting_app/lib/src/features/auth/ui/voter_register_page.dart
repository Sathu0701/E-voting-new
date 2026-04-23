import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/services/india_regions_service.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_role_providers.dart';
import '../../../core/supabase/supabase_providers.dart';
import 'auth_background.dart';

class VoterRegisterPage extends ConsumerStatefulWidget {
  const VoterRegisterPage({super.key});

  @override
  ConsumerState<VoterRegisterPage> createState() => _VoterRegisterPageState();
}

class _VoterRegisterPageState extends ConsumerState<VoterRegisterPage> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _aadhaarCtrl = TextEditingController();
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
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _aadhaarCtrl.dispose();
    super.dispose();
  }

  String _normalizePhone(String raw) =>
      raw.trim().replaceAll(RegExp(r'[\s\-()]+'), '');

  String _maskAadhaar(String aadhaar) {
    final digits = aadhaar.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return digits;
    final last4 = digits.substring(digits.length - 4);
    return 'XXXX-XXXX-$last4';
  }

  Future<String?> _askOtp(BuildContext context) async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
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
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
    return code;
  }

  Future<void> _register() async {
    if (_busy) return;

    final name = _nameCtrl.text.trim();
    final phone = _normalizePhone(_phoneCtrl.text);
    final aadhaarRaw = _aadhaarCtrl.text.trim();
    final stateId = _stateId;
    final districtId = _districtId;

    if (kDemoMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demo mode: please use email register.')),
      );
      return;
    }

    if (name.isEmpty || phone.isEmpty || aadhaarRaw.isEmpty || stateId == null || districtId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All fields are required.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final client = ref.read(supabaseClientProvider);

      // Supabase Phone OTP Flow
      await client.auth.signInWithOtp(phone: phone);

      if (!mounted) return;
      final code = await _askOtp(context);
      if (code == null || code.isEmpty) {
        setState(() => _busy = false);
        return;
      }

      final res = await client.auth.verifyOTP(
        phone: phone,
        token: code,
        type: OtpType.sms,
      );

      final user = res.user;
      if (user == null) throw StateError('Registration failed');

      final state = IndiaRegionsService.getStateById(stateId);
      final district = state?.districts.firstWhere(
        (d) => d.id == districtId,
        orElse: () => state.districts.first,
      );

      // Create profile in Supabase table
      await client.from('profiles').upsert({
        'id': user.id,
        'name': name,
        'phone': phone,
        'aadhaar_masked': _maskAadhaar(aadhaarRaw),
        'role': AppRoles.voter,
        'state_id': stateId,
        'state': state?.name,
        'district_id': districtId,
        'district': district?.name,
        'is_verified': false,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registered successfully.')),
      );
      context.go('/home');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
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
        title: const Text('Register (voter)'),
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
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Name'),
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Phone (E.164)',
                      hintText: '+911234567890',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _aadhaarCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Aadhaar (12 digits)',
                    ),
                  ),
                  const SizedBox(height: 12),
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
                  const SizedBox(height: 12),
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
                            child: CircularProgressIndicator(),
                          )
                        : const Text('Verify phone & register'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => context.push('/voter-login'),
                    child: const Text('Already registered? Login'),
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
