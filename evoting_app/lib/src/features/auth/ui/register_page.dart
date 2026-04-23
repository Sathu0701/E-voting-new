import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_auth.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/auth/auth_diagnostics.dart';
import '../../../core/services/india_regions_service.dart';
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
    if (e is FirebaseException && e.plugin == 'cloud_firestore') {
      if (e.code == 'permission-denied') {
        return 'Firestore permission denied. Deploy the repo Firestore rules and ensure signed-in users can create/read users/{uid}.';
      }
      return e.message ?? 'Firestore error: ${e.code}';
    }
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'Invalid email address.';
        case 'email-already-in-use':
          return 'That email is already registered.';
        case 'weak-password':
          return 'Password is too weak.';
        case 'operation-not-allowed':
          return 'Email/password sign-in is disabled in Firebase.';
        case 'network-request-failed':
          return 'Network error. Check your internet connection.';
        default:
          return e.message ?? e.toString();
      }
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
        final auth = ref.read(firebaseAuthProvider);
        final cred = await auth.createUserWithEmailAndPassword(
              email: _emailCtrl.text.trim(),
              password: _passCtrl.text,
            );

        final user = cred.user;
        if (user != null) {
          // Requirement 9: Mandatory debug logging.
          await logLoginDiagnostics(
            context: 'EmailRegister',
            user: user,
            firestore: ref.read(firestoreProvider),
          );

          final name = _nameCtrl.text.trim();
          if (name.isNotEmpty) {
            await user.updateDisplayName(name);
          }

          final state = IndiaRegionsService.getStateById(stateId);
          final district = state?.districts.firstWhere(
            (d) => d.id == districtId,
            orElse: () => state.districts.first,
          );

          // Requirement 7: Explicit user doc creation.
          await ref.read(firestoreProvider).doc('users/${user.uid}').set({
            'uid': user.uid,
            'email': user.email,
            'name': name.isEmpty ? null : name,
            'role': AppRoles.voter, // Strict: never register as admin.
            'stateId': stateId,
            'state': state?.name,
            'districtId': districtId,
            'district': district?.name,
            'isVerified': false,
            'createdAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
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

    return Scaffold(
      appBar: AppBar(title: const Text('Register')),
      body: AuthBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(16),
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
                    initialValue: states.any((s) => s.id == _stateId)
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
                    initialValue: districts.any((d) => d.id == _districtId)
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
    );
  }
}
