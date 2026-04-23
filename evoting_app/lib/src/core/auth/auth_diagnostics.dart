import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'user_role_providers.dart';

String _providerSummary(User user) {
  final parts = user.providerData.map((p) {
    final id = p.providerId;
    final detail = (p.email ?? p.phoneNumber ?? '').trim();
    return detail.isEmpty ? id : '$id($detail)';
  }).toList();
  return parts.isEmpty ? '(none)' : parts.join(', ');
}

Future<DocumentSnapshot<Map<String, dynamic>>> _getDocServerFirst(
  DocumentReference<Map<String, dynamic>> ref,
) async {
  try {
    return await ref
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 4));
  } catch (_) {
    return ref.get().timeout(const Duration(seconds: 3));
  }
}

/// Logs UID, providers, and role to help debug cross-provider UID mismatches.
///
/// Also warns if the same email is observed with a different UID on this device.
Future<void> logLoginDiagnostics({
  required String context,
  required User user,
  required FirebaseFirestore firestore,
}) async {
  debugPrint('[$context] UID: ${user.uid}');
  debugPrint('[$context] Providers: ${_providerSummary(user)}');
  debugPrint('[$context] Email: ${user.email ?? '(null)'}');
  debugPrint('[$context] Phone: ${user.phoneNumber ?? '(null)'}');
  debugPrint('[$context] Project: ${Firebase.app().options.projectId}');

  final email = (user.email ?? '').trim().toLowerCase();
  if (email.isNotEmpty) {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'auth.email_uid.$email';
      final previousUid = prefs.getString(key);
      if (previousUid != null && previousUid != user.uid) {
        debugPrint(
          '[WARN][$context] Different UID detected for same email: email=$email oldUid=$previousUid newUid=${user.uid}',
        );
        debugPrint('WARNING: Multiple UIDs detected for same user');
        debugPrint(
          '[WARN][$context] Consider account linking (Firebase Auth linkWithCredential).',
        );
      }
      await prefs.setString(key, user.uid);
    } catch (e) {
      debugPrint('[WARN][$context] Unable to persist email->uid mapping: $e');
    }
  }

  final phone = (user.phoneNumber ?? '').trim();
  if (phone.isNotEmpty) {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'auth.phone_uid.$phone';
      final previousUid = prefs.getString(key);
      if (previousUid != null && previousUid != user.uid) {
        debugPrint(
          '[WARN][$context] Different UID detected for same phone: phone=$phone oldUid=$previousUid newUid=${user.uid}',
        );
        debugPrint('WARNING: Multiple UIDs detected for same user');
        debugPrint(
          '[WARN][$context] Consider account linking (Firebase Auth linkWithCredential).',
        );
      }
      await prefs.setString(key, user.uid);
    } catch (e) {
      debugPrint('[WARN][$context] Unable to persist phone->uid mapping: $e');
    }
  }

  try {
    final snap = await _getDocServerFirst(firestore.doc('users/${user.uid}'));
    if (!snap.exists) {
      debugPrint('[$context] Role: (missing users/${user.uid})');
      return;
    }
    final role = UserRoleX.fromFirestoreValue(snap.data()?['role']);
    debugPrint('[$context] Role: ${role.firestoreValue ?? 'unknown'}');
  } catch (e) {
    debugPrint('[WARN][$context] Unable to read users/${user.uid}.role: $e');
  }
}

/// Ensures a minimal voter profile document exists.
///
/// This is safe because it always sets `role=voter` only when creating a missing doc.
/// It never upgrades to admin; admins must be promoted by an operator.
Future<void> ensureUserDocExistsAsVoter({
  required User user,
  required FirebaseFirestore firestore,
  String? district,
}) async {
  final usersRef = firestore.doc('users/${user.uid}');
  final snap = await _getDocServerFirst(usersRef);

  if (!snap.exists) {
    await usersRef.set({
      'uid': user.uid,
      'email': user.email,
      'phone': user.phoneNumber,
      'name': user.displayName,
      'role': AppRoles.voter,
      'district': (district ?? 'unknown').trim().isEmpty ? 'unknown' : district,
      'isVerified': false,
      'verified': false,
      'createdAt': FieldValue.serverTimestamp(),
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return;
  }

  // Existing doc: never overwrite role/district; only update metadata.
  await usersRef.set({
    'email': user.email,
    'phone': user.phoneNumber,
    'name': user.displayName,
    'lastLoginAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));
}
