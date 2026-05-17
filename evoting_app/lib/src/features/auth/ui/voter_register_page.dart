import 'dart:async';
import 'dart:ui';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/material.dart';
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

  String _normalizePhone(String raw) => raw.trim().replaceAll(RegExp(r'[\s\-()]+'), '');

  String _maskAadhaar(String aadhaar) {
    final digits = aadhaar.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return digits;
    final last4 = digits.substring(digits.length - 4);
    return 'XXXX-XXXX-$last4';
  }

  Future<void> _register() async {
    if (_busy) return;

    final name = _nameCtrl.text.trim();
    final phone = _normalizePhone(_phoneCtrl.text);
    final aadhaarRaw = _aadhaarCtrl.text.trim();
    final stateId = _stateId;
    final districtId = _districtId;

    if (name.isEmpty || phone.isEmpty || aadhaarRaw.isEmpty || stateId == null || districtId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('All verification fields are required.')));
      return;
    }

    setState(() => _busy = true);
    try {
      final client = ref.read(supabaseClientProvider);
      
      // LIVE SUPABASE SMS OTP REQUEST
      await client.auth.signInWithOtp(phone: phone);

      if (!mounted) return;
      final code = await _askOtp(context);
      if (code == null || code.isEmpty) {
        setState(() => _busy = false);
        return;
      }

      // VERIFY LIVE OTP
      final res = await client.auth.verifyOTP(phone: phone, token: code, type: OtpType.sms);
      final user = res.user;
      if (user == null) throw StateError('Identity verification failed');

      final state = IndiaRegionsService.getStateById(stateId);
      final district = state?.districts.firstWhere((d) => d.id == districtId, orElse: () => state.districts.first);

      // LIVE DATABASE ENROLLMENT
      await client.from('profiles').upsert({
        'id': user.id,
        'name': name,
        'phone': phone,
        'aadhaar_masked': _maskAadhaar(aadhaarRaw),
        'role': AppRoles.voter,
        'country_id': 'IN',
        'state_id': stateId,
        'state': state?.name,
        'district_id': districtId,
        'district': district?.name,
        'is_verified': false,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Voter successfully enrolled in production.')));
      context.go('/home');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askOtp(BuildContext context) async {
    final ctrl = TextEditingController();
    final accent = const Color(0xFFFFB800);
    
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
                  const Text('PRODUCTION OTP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 2, fontSize: 16)),
                  const SizedBox(height: 12),
                  const Text('Enter the secure 6-digit code sent to your mobile device.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 12)),
                  const SizedBox(height: 32),
                  _buildField(controller: ctrl, label: 'SMS PROTOCOL CODE', hint: '••••••', icon: Icons.sms_outlined),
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
                          child: const Text('VERIFY', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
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
                              child: Icon(Icons.how_to_vote_rounded, color: accent, size: 28),
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'VOTER ENROLLMENT',
                              style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 1),
                            ),
                            const SizedBox(height: 8),
                            const Text('Official Identity Verification Protocol', style: TextStyle(color: Colors.white38, fontSize: 13, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 40),
                            
                            _buildSectionTitle('LEGAL IDENTITY'),
                            const SizedBox(height: 20),
                            _buildField(controller: _nameCtrl, label: 'FULL LEGAL NAME', hint: 'John Doe', icon: Icons.person_outline),
                            const SizedBox(height: 20),
                            _buildField(controller: _aadhaarCtrl, label: 'AADHAAR IDENTIFICATION', hint: '12 Digit UID', icon: Icons.fingerprint_rounded),
                            const SizedBox(height: 20),
                            _buildField(controller: _phoneCtrl, label: 'SECURE MOBILE NUMBER', hint: '+91 ...', icon: Icons.phone_android_rounded, keyboardType: TextInputType.phone),
                            
                            const SizedBox(height: 40),
                            _buildSectionTitle('CONSTITUENCY ASSIGNMENT'),
                            const SizedBox(height: 16),
                            // Country field (pre-filled, read-only)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('COUNTRY', style: const TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.03),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.flag_rounded, color: Colors.white24, size: 18),
                                      const SizedBox(width: 12),
                                      const Text('India', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            _buildDropdown(
                              label: 'STATE / REGION',
                              value: states.any((s) => s.id == _stateId) ? _stateId : null,
                              items: states.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name, style: const TextStyle(fontSize: 14)))).toList(),
                              onChanged: (v) => setState(() { _stateId = v; _districtId = null; }),
                            ),
                            const SizedBox(height: 20),
                            _buildDropdown(
                              label: 'DISTRICT / LOCALITY',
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
                                  : const Text('INITIATE ENROLLMENT', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 14)),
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
                                      const TextSpan(text: "Already enrolled? "),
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

  Widget _buildField({required TextEditingController controller, required String label, required String hint, required IconData icon, bool isSecret = false, TextInputType? keyboardType}) {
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
            keyboardType: keyboardType,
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
              hint: const Text('Select Constituency...', style: TextStyle(color: Colors.white24, fontSize: 13)),
            ),
          ),
        ),
      ],
    );
  }
}
