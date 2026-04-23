import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/user_role_providers.dart';
import '../../../core/config/backend_mode.dart';
import '../../../core/demo/demo_elections.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../../core/services/india_regions_service.dart';
import '../models/admin_models.dart';

bool _hasAdminAccess(Ref ref) {
  final access = ref.watch(userRoleAccessStateProvider);
  return access.status == UserRoleAccessStatus.admin;
}

AdminElection _mapDemoElection(DemoElection e) {
  final selection = IndiaRegionsService.selectionFromNames(
    stateName: 'Karnataka',
    districtName: e.district,
  );

  return AdminElection(
    id: e.id,
    title: e.title,
    description: e.description,
    stateId: selection.stateId ?? 'KARNATAKA',
    district: e.district,
    districtId: selection.districtId,
    districtIds: selection.districtId == null
        ? const <String>[]
        : <String>[selection.districtId!],
    targetRegions: selection.regionKeys,
    isActive: e.isEnabled,
    startTime: e.startDate,
    endTime: e.endDate,
    status: e.status,
  );
}

AdminCandidate _mapDemoCandidate(DemoCandidate c) {
  return AdminCandidate(
    id: c.id,
    electionId: c.electionId,
    displayName: c.displayName,
    party: c.party,
    description: c.description,
    imageUrl: c.imageUrl,
  );
}

AdminElection _mapSupabaseElection(Map<String, dynamic> data) {
  final stateId = data['state_id'] as String?;
  final districtIds = (data['district_ids'] as List?)?.whereType<String>().toList() ?? const [];
  
  return AdminElection(
    id: data['id'].toString(),
    title: data['title'] ?? '',
    description: data['description'],
    stateId: stateId ?? 'UNKNOWN',
    district: data['district'] ?? 'unknown',
    districtId: data['district_id'],
    districtIds: districtIds,
    targetRegions: data['region_key'] != null ? [data['region_key']] : [],
    isActive: data['status'] == 'active',
    status: data['status'] ?? 'draft',
    startTime: DateTime.tryParse(data['start_date'] ?? ''),
    endTime: DateTime.tryParse(data['end_date'] ?? ''),
  );
}

AdminCandidate _mapSupabaseCandidate(String electionId, Map<String, dynamic> data) {
  return AdminCandidate(
    id: data['id'].toString(),
    electionId: electionId,
    displayName: data['name'] ?? '',
    party: data['party'],
    description: data['description'],
    imageUrl: data['symbol_url'],
  );
}

final _supabaseAdminElectionsStreamProvider = StreamProvider<List<AdminElection>>((ref) {
  if (!_hasAdminAccess(ref)) return Stream.value([]);
  final client = ref.read(supabaseClientProvider);
  
  return client.from('elections').stream(primaryKey: ['id']).order('created_at').map((data) {
    return data.map(_mapSupabaseElection).toList();
  });
});

final adminElectionsProvider = Provider<AsyncValue<List<AdminElection>>>((ref) {
  if (kDemoMode) {
    final elections = ref.watch(demoElectionsListProvider);
    return AsyncValue.data(elections.map(_mapDemoElection).toList());
  }
  return ref.watch(_supabaseAdminElectionsStreamProvider);
});

final _supabaseAdminCandidatesStreamProvider = StreamProvider.family<List<AdminCandidate>, String>((ref, electionId) {
  if (!_hasAdminAccess(ref)) return Stream.value([]);
  final client = ref.read(supabaseClientProvider);
  
  return client.from('candidates').stream(primaryKey: ['id']).eq('election_id', electionId).map((data) {
    return data.map((d) => _mapSupabaseCandidate(electionId, d)).toList();
  });
});

final adminCandidatesProvider = Provider.family<AsyncValue<List<AdminCandidate>>, String>((ref, electionId) {
  if (kDemoMode) {
    final candidates = ref.watch(demoCandidatesProvider(electionId));
    return AsyncValue.data(candidates.map(_mapDemoCandidate).toList());
  }
  return ref.watch(_supabaseAdminCandidatesStreamProvider(electionId));
});

final adminActiveElectionsCountProvider = StreamProvider<int>((ref) {
  if (kDemoMode) return Stream.value(2);
  final client = ref.read(supabaseClientProvider);
  return client.from('elections').stream(primaryKey: ['id']).eq('status', 'active').map((data) => data.length);
});

final adminTotalVotersProvider = StreamProvider<int>((ref) {
  if (kDemoMode) return Stream.value(1500);
  final client = ref.read(supabaseClientProvider);
  return client.from('profiles').stream(primaryKey: ['id']).eq('role', 'voter').map((data) => data.length);
});

final adminTotalVotesProvider = StreamProvider<int>((ref) {
  if (kDemoMode) return Stream.value(750);
  final client = ref.read(supabaseClientProvider);
  return client.from('votes').stream(primaryKey: ['id']).map((data) => data.length);
});

final adminElectionResultsProvider = StreamProvider.family<List<({String candidateId, String name, int votes, String? party})>, String>((ref, electionId) {
  if (kDemoMode) {
    return Stream.value([
      (candidateId: 'a', name: 'A', votes: 10, party: 'P1'),
      (candidateId: 'b', name: 'B', votes: 5, party: 'P2'),
    ]);
  }
  final client = ref.read(supabaseClientProvider);
  
  // Real-time results: combine candidates with vote counts
  return client.from('candidates').stream(primaryKey: ['id']).eq('election_id', electionId).asyncMap((candidates) async {
    final results = <({String candidateId, String name, int votes, String? party})>[];
    for (final c in candidates) {
      final voteRes = await client.from('votes').select('*', const FetchOptions(count: CountOption.exact)).eq('candidate_id', c['id']);
      results.add((
        candidateId: c['id'].toString(),
        name: c['name'] ?? '',
        votes: voteRes.count ?? 0,
        party: c['party'],
      ));
    }
    results.sort((a, b) => b.votes.compareTo(a.votes));
    return results;
  });
});
