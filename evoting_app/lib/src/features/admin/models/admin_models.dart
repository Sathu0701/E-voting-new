class AdminElection {
  // 'draft' | 'active' | 'ended'

  const AdminElection({
    required this.id,
    required this.title,
    required this.status,
    required this.stateId,
    required this.district,
    required this.isActive,
    this.countryId = 'IN',
    this.scope = 'district',
    this.districtId,
    this.districtIds = const <String>[],
    this.targetRegions = const <String>[],
    this.description,
    this.startTime,
    this.endTime,
  });
  final String id;
  final String title;
  final String? description;
  final String countryId;
  final String scope;
  final String stateId;
  final String? districtId;
  final List<String> districtIds;
  final List<String> targetRegions;
  final String district;
  final DateTime? startTime;
  final DateTime? endTime;
  final bool isActive;
  final String status;

  // Backwards-compatible getters for existing UI.
  DateTime? get startDate => startTime;
  DateTime? get endDate => endTime;
  bool get isEnabled => isActive;
}

class AdminElectionDraft {
  const AdminElectionDraft({
    required this.title,
    required this.stateId,
    required this.district,
    required this.startTime,
    required this.endTime,
    required this.isActive,
    this.countryId = 'IN',
    this.scope = 'district',
    this.districtId,
    this.districtIds = const <String>[],
    this.description,
  });
  final String title;
  final String? description;
  final String countryId;
  final String stateId;
  final String district;
  final String? districtId;
  final List<String> districtIds;
  /// 'national' | 'state' | 'district'
  final String scope;
  final DateTime startTime;
  final DateTime endTime;
  final bool isActive;

  // Backwards-compatible getters for existing service/UI.
  DateTime get startDate => startTime;
  DateTime get endDate => endTime;
  bool get isEnabled => isActive;
}

class AdminCandidate {
  const AdminCandidate({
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
