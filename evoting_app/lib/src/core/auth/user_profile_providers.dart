import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/backend_mode.dart';
import '../demo/demo_auth.dart';
import '../supabase/supabase_providers.dart';
import '../services/india_regions_service.dart';
import 'user_role_providers.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.role,
    required this.verified,
    this.name,
    this.phone,
    this.aadhaarMasked,
    this.stateId,
    this.state,
    this.districtId,
    this.district,
    this.regionKeys = const <String>[],
    this.hasVoted,
  });
  final String uid;
  final UserRole role;
  final bool verified;
  final String? name;
  final String? phone;
  final String? aadhaarMasked;
  final String? stateId;
  final String? state;
  final String? districtId;
  final String? district;
  final List<String> regionKeys;
  final Map<String, bool>? hasVoted;

  static UserProfile fromSupabase({
    required String uid,
    required Map<String, dynamic> data,
  }) {
    final hasVotedRaw = data['has_voted'];
    Map<String, bool>? hasVoted;
    if (hasVotedRaw is Map) {
      final m = <String, bool>{};
      hasVotedRaw.forEach((k, v) {
        if (k is String) {
          m[k] = v == true;
        }
      });
      hasVoted = m;
    }

    final stateName = data['state'] as String?;
    final districtName = data['district'] as String?;
    
    // Recovery logic: if IDs are missing, try to find them by name
    final stateId =
        (data['state_id'] as String?) ??
        (stateName != null ? IndiaRegionsService.stateIdFromName(stateName) : null);
        
    final districtId =
        (data['district_id'] as String?) ??
        (stateId == null || districtName == null
            ? null
            : IndiaRegionsService.districtIdFromName(
                stateId: stateId,
                districtName: districtName,
              ));
    final regionKeys = <String>{
      if ((data['region_key'] as String?)?.trim().isNotEmpty == true)
        (data['region_key'] as String).trim(),
      ...((data['region_keys'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const []),
      if (stateId != null) 'IN_$stateId',
      if (stateId != null && districtId != null) 'IN_${stateId}_$districtId',
    }.toList(growable: false);

    return UserProfile(
      uid: uid,
      role: UserRoleX.fromFirestoreValue(data['role']),
      verified: (data['is_verified'] as bool?) ?? false,
      name: data['name'] as String?,
      phone: data['phone'] as String?,
      aadhaarMasked: data['aadhaar_masked'] as String?,
      stateId: stateId,
      state: stateName,
      districtId: districtId,
      district: districtName,
      regionKeys: regionKeys,
      hasVoted: hasVoted,
    );
  }
}

/// Emits the current user's profile doc as it changes.
final userProfileChangesProvider = Provider.autoDispose<Stream<UserProfile?>>((
  ref,
) {
  if (kDemoMode) {
    Stream<UserProfile?> stream() async* {
      final demo = ref.read(demoAuthUserProvider);
      if (demo == null) {
        yield null;
      } else {
        yield UserProfile(
          uid: demo.uid,
          role: UserRoleX.fromFirestoreValue(demo.role),
          verified: true,
          name: demo.email,
          stateId: 'DEMO',
          state: 'demo',
          districtId: 'DEMO',
          district: 'demo',
          regionKeys: const ['IN_DEMO', 'IN_DEMO_DEMO'],
        );
      }

      yield* ref.read(demoAuthStateChangesProvider).map((u) {
        if (u == null) return null;
        return UserProfile(
          uid: u.uid,
          role: UserRoleX.fromFirestoreValue(u.role),
          verified: true,
          name: u.email,
          stateId: 'DEMO',
          state: 'demo',
          districtId: 'DEMO',
          district: 'demo',
          regionKeys: const ['IN_DEMO', 'IN_DEMO_DEMO'],
        );
      });
    }

    return stream().distinct((a, b) => a?.uid == b?.uid && a?.role == b?.role);
  }

  final client = ref.read(supabaseClientProvider);
  final auth = ref.read(supabaseAuthProvider);

  Stream<UserProfile?> profileStreamForUser(String uid) async* {
    try {
      final res = await client
          .from('profiles')
          .select()
          .eq('id', uid)
          .maybeSingle();
      if (res != null) {
        yield UserProfile.fromSupabase(uid: uid, data: res);
      } else {
        yield null;
      }
    } catch (_) {
      yield null;
    }

    yield* client
        .from('profiles')
        .stream(primaryKey: ['id'])
        .eq('id', uid)
        .map((data) {
          if (data.isEmpty) return null;
          return UserProfile.fromSupabase(uid: uid, data: data.first);
        });
  }

  final stream = auth.onAuthStateChange
      .distinct((a, b) => a.session?.user?.id == b.session?.user?.id)
      .asyncExpand((state) {
        final user = state.session?.user;
        if (user == null) return Stream.value(null);
        return profileStreamForUser(user.id);
      })
      .distinct((a, b) {
        return a?.uid == b?.uid &&
            a?.role == b?.role &&
            a?.verified == b?.verified &&
            a?.stateId == b?.stateId &&
            a?.districtId == b?.districtId &&
            a?.district == b?.district;
      });

  return stream.asBroadcastStream();
});

final userProfileStreamProvider = StreamProvider<UserProfile?>((ref) {
  return ref.watch(userProfileChangesProvider);
});
