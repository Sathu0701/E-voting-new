import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'user_role_providers.dart';

/// Logs ID, providers, and role to help debug UID mismatches.
Future<void> logLoginDiagnostics({
  required String context,
  required User user,
  required SupabaseClient client,
}) async {
  debugPrint('[$context] ID: ${user.id}');
  debugPrint('[$context] Email: ${user.email ?? '(null)'}');
  debugPrint('[$context] Phone: ${user.phone ?? '(null)'}');

  final email = (user.email ?? '').trim().toLowerCase();
  if (email.isNotEmpty) {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'auth.email_uid.$email';
      final previousId = prefs.getString(key);
      if (previousId != null && previousId != user.id) {
        debugPrint(
          '[WARN][$context] Different ID detected for same email: email=$email oldId=$previousId newId=${user.id}',
        );
      }
      await prefs.setString(key, user.id);
    } catch (e) {
      debugPrint('[WARN][$context] Unable to persist email->id mapping: $e');
    }
  }

  try {
    final res = await client
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .maybeSingle();
    
    if (res == null) {
      debugPrint('[$context] Role: (missing profiles/${user.id})');
      return;
    }
    final role = UserRoleX.fromFirestoreValue(res['role']);
    debugPrint('[$context] Role: ${role.firestoreValue ?? 'unknown'}');
  } catch (e) {
    debugPrint('[WARN][$context] Unable to read profiles/${user.id}.role: $e');
  }
}

/// Ensures a minimal voter profile exists in Supabase.
Future<void> ensureUserDocExistsAsVoter({
  required User user,
  required SupabaseClient client,
  String? districtId,
  String? stateId,
}) async {
  try {
    final res = await client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (res == null) {
      await client.from('profiles').insert({
        'id': user.id,
        'name': user.userMetadata?['name'],
        'role': AppRoles.voter,
        'state_id': stateId,
        'district_id': districtId,
        'is_verified': false,
      });
    } else {
      await client.from('profiles').update({
        'name': user.userMetadata?['name'],
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', user.id);
    }
  } catch (e) {
    debugPrint('[ERROR] ensureUserDocExistsAsVoter failed: $e');
  }
}
