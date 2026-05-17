import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/regions/election_policy.dart';
import '../../../core/services/india_regions_service.dart';
import '../models/admin_models.dart';

abstract class AdminService {
  Future<String> createElection(AdminElectionDraft draft);

  Future<void> updateElection({
    required String electionId,
    required AdminElectionDraft draft,
  });

  Future<void> setElectionStatus({
    required String electionId,
    required String status,
  });

  Future<void> setElectionEnabled({
    required String electionId,
    required bool isEnabled,
  });

  Future<String> addCandidate({
    required String electionId,
    required String displayName,
    String? party,
    String? description,
    String? imageUrl,
  });

  Future<void> deleteCandidate({
    required String electionId,
    required String candidateId,
  });

  Future<void> updateCandidate({
    required String electionId,
    required String candidateId,
    required String displayName,
    String? party,
    String? description,
    String? imageUrl,
  });

  Future<void> verifyVoter({required String voterId, required bool isVerified});
}

final adminServiceProvider = Provider<AdminService>((ref) {
  if (kDemoMode) {
    return _DemoAdminService(ref);
  }
  return _SupabaseAdminService(ref);
});

class _DemoAdminService implements AdminService {
  _DemoAdminService(this._ref);
  final Ref _ref;

  DemoElectionsController get _demo =>
      _ref.read(demoElectionsControllerProvider.notifier);

  @override
  Future<String> createElection(AdminElectionDraft draft) {
    return _demo.createElection(
      title: draft.title,
      description: draft.description,
      district: draft.district,
      startDate: draft.startDate,
      endDate: draft.endDate,
      isEnabled: draft.isEnabled,
    );
  }

  @override
  Future<void> updateElection({
    required String electionId,
    required AdminElectionDraft draft,
  }) async {
    await _demo.updateElection(
      electionId: electionId,
      title: draft.title,
      description: draft.description,
      district: draft.district,
      startDate: draft.startDate,
      endDate: draft.endDate,
      isEnabled: draft.isEnabled,
    );
  }

  @override
  Future<void> setElectionStatus({
    required String electionId,
    required String status,
  }) async {
    await _demo.setElectionStatus(electionId: electionId, status: status);
  }

  @override
  Future<void> setElectionEnabled({
    required String electionId,
    required bool isEnabled,
  }) async {
    await _demo.setElectionEnabled(electionId: electionId, isEnabled: isEnabled);
  }

  @override
  Future<String> addCandidate({
    required String electionId,
    required String displayName,
    String? party,
    String? description,
    String? imageUrl,
  }) {
    return _demo.addCandidate(
      electionId: electionId,
      displayName: displayName,
      party: party,
      description: description,
      imageUrl: imageUrl,
    );
  }

  @override
  Future<void> deleteCandidate({
    required String electionId,
    required String candidateId,
  }) {
    return _demo.deleteCandidate(
      electionId: electionId,
      candidateId: candidateId,
    );
  }

  @override
  Future<void> updateCandidate({
    required String electionId,
    required String candidateId,
    required String displayName,
    String? party,
    String? description,
    String? imageUrl,
  }) {
    return _demo.updateCandidate(
      electionId: electionId,
      candidateId: candidateId,
      displayName: displayName,
      party: party,
      description: description,
      imageUrl: imageUrl,
    );
  }

  @override
  Future<void> verifyVoter({
    required String voterId,
    required bool isVerified,
  }) async => {};
}

class _SupabaseAdminService implements AdminService {
  _SupabaseAdminService(this._ref);
  final Ref _ref;

  SupabaseClient get _client => _ref.read(supabaseClientProvider);

  String _requireAdminUid() {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Not signed in');
    return uid;
  }

  @override
  Future<String> createElection(AdminElectionDraft draft) async {
    _requireAdminUid();
    final districtId = draft.districtId?.trim();
    final targetRegions = ElectionPolicy.buildTargetRegions(
      stateId: draft.stateId,
      districtId: districtId,
      districtIds: draft.districtIds,
      scope: draft.scope,
    );

    final res = await _client.from('elections').insert({
      'title': draft.title.trim(),
      'description': draft.description?.trim(),
      'country_id': draft.countryId,
      'scope': draft.scope,
      'state_id': draft.scope == 'national' ? null : draft.stateId,
      'district_id': draft.scope == 'district' ? districtId : null,
      'district_ids': draft.scope == 'district' ? draft.districtIds : [],
      'status': 'draft',
      'scope': draft.scope,
      'start_date': draft.startDate.toIso8601String(),
      'end_date': draft.endDate.toIso8601String(),
      'region_key': targetRegions.firstOrNull,
    }).select('id').single();

    return res['id'].toString();
  }

  @override
  Future<void> updateElection({
    required String electionId,
    required AdminElectionDraft draft,
  }) async {
    _requireAdminUid();
    final districtId = draft.districtId?.trim();

    await _client.from('elections').update({
      'title': draft.title.trim(),
      'description': draft.description?.trim(),
      'country_id': draft.countryId,
      'scope': draft.scope,
      'state_id': draft.scope == 'national' ? null : draft.stateId,
      'district_id': draft.scope == 'district' ? districtId : null,
      'district_ids': draft.scope == 'district' ? draft.districtIds : [],
      'start_date': draft.startDate.toIso8601String(),
      'end_date': draft.endDate.toIso8601String(),
    }).eq('id', electionId);
  }

  @override
  Future<void> setElectionStatus({
    required String electionId,
    required String status,
  }) async {
    await _client.from('elections').update({'status': status}).eq('id', electionId);
  }

  @override
  Future<void> setElectionEnabled({
    required String electionId,
    required bool isEnabled,
  }) async {
    await _client.from('elections').update({'status': isEnabled ? 'active' : 'draft'}).eq('id', electionId);
  }

  @override
  Future<String> addCandidate({
    required String electionId,
    required String displayName,
    String? party,
    String? description,
    String? imageUrl,
  }) async {
    final res = await _client.from('candidates').insert({
      'election_id': electionId,
      'name': displayName.trim(),
      'party': party?.trim(),
      'symbol_url': imageUrl?.trim(),
    }).select('id').single();

    return res['id'].toString();
  }

  @override
  Future<void> deleteCandidate({
    required String electionId,
    required String candidateId,
  }) async {
    await _client.from('candidates').delete().eq('id', candidateId);
  }

  @override
  Future<void> updateCandidate({
    required String electionId,
    required String candidateId,
    required String displayName,
    String? party,
    String? description,
    String? imageUrl,
  }) async {
    await _client.from('candidates').update({
      'name': displayName.trim(),
      'party': party?.trim(),
      'symbol_url': imageUrl?.trim(),
    }).eq('id', candidateId);
  }

  @override
  Future<void> verifyVoter({required String voterId, required bool isVerified}) async {
    await _client.from('profiles').update({'is_verified': isVerified}).eq('id', voterId);
  }
}
