import 'package:flutter_riverpod/flutter_riverpod.dart';

class DemoElection {
  // 'draft' | 'active' | 'ended'

  const DemoElection({
    required this.id,
    required this.title,
    required this.district,
    required this.isEnabled,
    required this.status,
    this.districtIds = const <String>[],
    this.description,
    this.startDate,
    this.endDate,
  });
  final String id;
  final String title;
  final String district;
  final List<String> districtIds;
  final bool isEnabled;
  final String? description;
  final DateTime? startDate;
  final DateTime? endDate;
  final String status;

  // Backwards-compatible getters used by older/demo UI.
  String get name => title;
  DateTime? get startsAt => startDate;
  DateTime? get endsAt => endDate;
}

class DemoCandidate {
  const DemoCandidate({
    required this.id,
    required this.electionId,
    required this.displayName,
    this.party,
    this.description,
    this.imageUrl,
  });
  final String id;
  final String electionId;
  final String displayName;
  final String? party;
  final String? description;
  final String? imageUrl;
}

class DemoResults {
  const DemoResults({
    required this.totalVotes,
    required this.uniqueVoters,
    required this.perCandidate,
  });
  final int totalVotes;
  final int uniqueVoters;
  final Map<String, int> perCandidate;
}

class DemoElectionsState {
  const DemoElectionsState({
    required this.elections,
    required this.candidatesByElection,
    required this.votesByElection,
  });
  final List<DemoElection> elections;
  final Map<String, List<DemoCandidate>> candidatesByElection;

  /// electionId -> (uid -> candidateId)
  final Map<String, Map<String, String>> votesByElection;

  DemoResults resultsFor(String electionId) {
    final votes = votesByElection[electionId] ?? const {};
    final perCandidate = <String, int>{};
    for (final candId in votes.values) {
      perCandidate[candId] = (perCandidate[candId] ?? 0) + 1;
    }
    return DemoResults(
      totalVotes: votes.length,
      uniqueVoters: votes.length,
      perCandidate: perCandidate,
    );
  }
}

class DemoElectionsController extends StateNotifier<DemoElectionsState> {
  DemoElectionsController()
    : super(
        DemoElectionsState(
          elections: const [
            DemoElection(
              id: 'election-1',
              title: 'Class President 2026',
              district: 'demo',
              isEnabled: true,
              status: 'active',
              description: 'Student council class president election.',
            ),
            DemoElection(
              id: 'election-2',
              title: 'Homecoming Court',
              district: 'demo',
              isEnabled: true,
              status: 'active',
              description: 'Vote for the homecoming court nominees.',
            ),
          ],
          candidatesByElection: const {
            'election-1': [
              DemoCandidate(
                id: 'cand-1',
                electionId: 'election-1',
                displayName: 'Alice Johnson',
                party: 'Independent',
              ),
              DemoCandidate(
                id: 'cand-2',
                electionId: 'election-1',
                displayName: 'Bob Smith',
                party: 'Unity',
              ),
              DemoCandidate(
                id: 'cand-3',
                electionId: 'election-1',
                displayName: 'Carol White',
                party: 'Progress',
              ),
            ],
            'election-2': [
              DemoCandidate(
                id: 'cand-4',
                electionId: 'election-2',
                displayName: 'Diana Prince',
                party: 'Blue',
              ),
              DemoCandidate(
                id: 'cand-5',
                electionId: 'election-2',
                displayName: 'Emma Davis',
                party: 'Red',
              ),
            ],
          },
          votesByElection: const {},
        ),
      );

  Future<String> createElection({
    required String title,
    String? description,
    required String district,
    required DateTime startDate,
    required DateTime endDate,
    required bool isEnabled,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw StateError('Election title is required');
    }
    final trimmedDistrict = district.trim();
    if (trimmedDistrict.isEmpty) {
      throw StateError('District is required');
    }
    if (!startDate.isBefore(endDate)) {
      throw StateError('Start date must be before end date');
    }

    final id =
        'election-${state.elections.length + 1}-${DateTime.now().millisecondsSinceEpoch}';
    final election = DemoElection(
      id: id,
      title: trimmedTitle,
      district: trimmedDistrict,
      isEnabled: isEnabled,
      status: 'draft',
      description: (description == null || description.trim().isEmpty)
          ? null
          : description.trim(),
      districtIds: const [],
      startDate: startDate,
      endDate: endDate,
    );

    state = DemoElectionsState(
      elections: [election, ...state.elections],
      candidatesByElection: {...state.candidatesByElection, id: const []},
      votesByElection: state.votesByElection,
    );

    return id;
  }

  Future<void> updateElection({
    required String electionId,
    required String title,
    String? description,
    required String district,
    required DateTime startDate,
    required DateTime endDate,
    required bool isEnabled,
  }) async {
    final existing = electionById(electionId);
    if (existing == null) throw StateError('Election not found');

    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) throw StateError('Election title is required');

    final trimmedDistrict = district.trim();
    if (trimmedDistrict.isEmpty) throw StateError('District is required');

    if (!startDate.isBefore(endDate)) {
      throw StateError('Start date must be before end date');
    }

    final updatedElection = DemoElection(
      id: existing.id,
      title: trimmedTitle,
      district: trimmedDistrict,
      isEnabled: isEnabled,
      status: existing.status,
      description: (description == null || description.trim().isEmpty)
          ? null
          : description.trim(),
      districtIds: existing.districtIds,
      startDate: startDate,
      endDate: endDate,
    );

    state = DemoElectionsState(
      elections: state.elections
          .map((e) => e.id == electionId ? updatedElection : e)
          .toList(growable: false),
      candidatesByElection: state.candidatesByElection,
      votesByElection: state.votesByElection,
    );
  }

  Future<void> setElectionStatus({
    required String electionId,
    required String status,
  }) async {
    final existing = electionById(electionId);
    if (existing == null) throw StateError('Election not found');

    final normalizedStatus =
        (status == 'draft' || status == 'active' || status == 'ended')
        ? status
        : 'draft';
    if (existing.status == normalizedStatus) return;

    final updatedElection = DemoElection(
      id: existing.id,
      title: existing.title,
      district: existing.district,
      isEnabled: existing.isEnabled,
      status: normalizedStatus,
      description: existing.description,
      districtIds: existing.districtIds,
      startDate: existing.startDate,
      endDate: existing.endDate,
    );

    state = DemoElectionsState(
      elections: state.elections
          .map((e) => e.id == electionId ? updatedElection : e)
          .toList(growable: false),
      candidatesByElection: state.candidatesByElection,
      votesByElection: state.votesByElection,
    );
  }

  Future<void> setElectionEnabled({
    required String electionId,
    required bool isEnabled,
  }) async {
    final existing = electionById(electionId);
    if (existing == null) throw StateError('Election not found');
    if (existing.isEnabled == isEnabled) return;

    final updatedElection = DemoElection(
      id: existing.id,
      title: existing.title,
      district: existing.district,
      isEnabled: isEnabled,
      status: existing.status,
      description: existing.description,
      districtIds: existing.districtIds,
      startDate: existing.startDate,
      endDate: existing.endDate,
    );

    state = DemoElectionsState(
      elections: state.elections
          .map((e) => e.id == electionId ? updatedElection : e)
          .toList(growable: false),
      candidatesByElection: state.candidatesByElection,
      votesByElection: state.votesByElection,
    );
  }

  Future<String> addCandidate({
    required String electionId,
    required String displayName,
    String? party,
    String? description,
    String? imageUrl,
  }) async {
    final election = electionById(electionId);
    if (election == null) throw StateError('Election not found');

    final trimmedName = displayName.trim();
    if (trimmedName.isEmpty) throw StateError('Candidate name is required');

    final candidateId =
        'cand-${DateTime.now().millisecondsSinceEpoch}-${state.candidatesByElection.length + 1}';
    final candidate = DemoCandidate(
      id: candidateId,
      electionId: electionId,
      displayName: trimmedName,
      party: (party == null || party.trim().isEmpty) ? null : party.trim(),
      description: (description == null || description.trim().isEmpty)
          ? null
          : description.trim(),
      imageUrl: (imageUrl == null || imageUrl.trim().isEmpty)
          ? null
          : imageUrl.trim(),
    );

    final existing = state.candidatesByElection[electionId] ?? const [];
    state = DemoElectionsState(
      elections: state.elections,
      candidatesByElection: {
        ...state.candidatesByElection,
        electionId: [candidate, ...existing],
      },
      votesByElection: state.votesByElection,
    );

    return candidateId;
  }

  Future<void> deleteCandidate({
    required String electionId,
    required String candidateId,
  }) async {
    final existing = state.candidatesByElection[electionId] ?? const [];
    if (existing.isEmpty) return;

    final newCandidates = existing
        .where((c) => c.id != candidateId)
        .toList(growable: false);

    // Remove any votes that referenced the deleted candidate to keep demo results coherent.
    final newVotesByElection = <String, Map<String, String>>{
      ...state.votesByElection,
    };
    final electionVotes = <String, String>{
      ...(newVotesByElection[electionId] ?? const {}),
    };
    electionVotes.removeWhere(
      (_, votedCandidateId) => votedCandidateId == candidateId,
    );
    newVotesByElection[electionId] = electionVotes;

    state = DemoElectionsState(
      elections: state.elections,
      candidatesByElection: {
        ...state.candidatesByElection,
        electionId: newCandidates,
      },
      votesByElection: newVotesByElection,
    );
  }

  Future<void> updateCandidate({
    required String electionId,
    required String candidateId,
    required String displayName,
    String? party,
    String? description,
    String? imageUrl,
  }) async {
    final trimmedName = displayName.trim();
    if (trimmedName.isEmpty) throw StateError('Candidate name is required');

    final existing = state.candidatesByElection[electionId] ?? const [];
    if (existing.isEmpty) return;

    final updated = existing
        .map(
          (c) => c.id == candidateId
              ? DemoCandidate(
                  id: c.id,
                  electionId: c.electionId,
                  displayName: trimmedName,
                  party: (party == null || party.trim().isEmpty)
                      ? null
                      : party.trim(),
                  description:
                      (description == null || description.trim().isEmpty)
                      ? null
                      : description.trim(),
                  imageUrl: (imageUrl == null || imageUrl.trim().isEmpty)
                      ? null
                      : imageUrl.trim(),
                )
              : c,
        )
        .toList(growable: false);

    state = DemoElectionsState(
      elections: state.elections,
      candidatesByElection: {
        ...state.candidatesByElection,
        electionId: updated,
      },
      votesByElection: state.votesByElection,
    );
  }

  DemoElection? electionById(String id) {
    for (final e in state.elections) {
      if (e.id == id) return e;
    }
    return null;
  }

  List<DemoCandidate> candidatesFor(String electionId) {
    return state.candidatesByElection[electionId] ?? const [];
  }

  DemoCandidate? candidateById(String electionId, String candidateId) {
    for (final c in candidatesFor(electionId)) {
      if (c.id == candidateId) return c;
    }
    return null;
  }

  /// Returns a demo receipt string.
  Future<String> castVote({
    required String electionId,
    required String candidateId,
    required String uid,
  }) async {
    final election = electionById(electionId);
    if (election == null) throw StateError('Election not found');
    if (election.status != 'active' || !election.isEnabled) {
      throw StateError('Election is not accepting votes');
    }

    final candidate = candidateById(electionId, candidateId);
    if (candidate == null) throw StateError('Candidate not found');

    final existing = state.votesByElection[electionId]?[uid];
    if (existing != null) {
      throw StateError('You have already voted in this election.');
    }

    final newVotesByElection = <String, Map<String, String>>{
      ...state.votesByElection,
    };
    final electionVotes = <String, String>{
      ...(newVotesByElection[electionId] ?? const {}),
    };
    electionVotes[uid] = candidateId;
    newVotesByElection[electionId] = electionVotes;

    state = DemoElectionsState(
      elections: state.elections,
      candidatesByElection: state.candidatesByElection,
      votesByElection: newVotesByElection,
    );

    return 'demo-receipt-$electionId-$candidateId-${electionVotes.length}';
  }
}

final demoElectionsControllerProvider =
    StateNotifierProvider<DemoElectionsController, DemoElectionsState>((ref) {
      return DemoElectionsController();
    });

final demoElectionsListProvider = Provider<List<DemoElection>>((ref) {
  return ref.watch(demoElectionsControllerProvider).elections;
});

final demoElectionProvider = Provider.family<DemoElection?, String>((ref, id) {
  return ref.read(demoElectionsControllerProvider.notifier).electionById(id);
});

final demoCandidatesProvider = Provider.family<List<DemoCandidate>, String>((
  ref,
  electionId,
) {
  return ref
          .watch(demoElectionsControllerProvider)
          .candidatesByElection[electionId] ??
      const [];
});

final demoResultsProvider = Provider.family<DemoResults, String>((
  ref,
  electionId,
) {
  final state = ref.watch(demoElectionsControllerProvider);
  return state.resultsFor(electionId);
});
