class ElectionPolicy {
  static List<String> buildTargetRegions({
    required String stateId,
    String? districtId,
    List<String> districtIds = const <String>[],
    String scope = 'district',
  }) {
    final regions = <String>['IN', 'IN_$stateId'];
    if (scope == 'district' && districtId != null && districtId.isNotEmpty) {
      regions.add('IN_${stateId}_$districtId');
    }
    if (scope == 'multi_district') {
      for (final id in districtIds) {
        if (id.trim().isNotEmpty) {
          regions.add('IN_${stateId}_${id.trim()}');
        }
      }
    }
    return regions.toSet().toList(growable: false);
  }

  static bool canVoterAccessElection({
    required List<String> userRegionKeys,
    required List<String> targetRegions,
  }) {
    final user = userRegionKeys.toSet();
    for (final region in targetRegions) {
      if (user.contains(region)) return true;
    }
    return false;
  }

  static bool electionsOverlap({
    required DateTime existingStart,
    required DateTime existingEnd,
    required DateTime newStart,
    required DateTime newEnd,
  }) {
    return existingStart.isBefore(newEnd) && existingEnd.isAfter(newStart);
  }

  static bool hasElectionConflict({
    required List<Map<String, dynamic>> existingElections,
    required String stateId,
    String? districtId,
    List<String> districtIds = const <String>[],
    required DateTime newStart,
    required DateTime newEnd,
    String scope = 'district',
  }) {
    final newTargets = buildTargetRegions(
      stateId: stateId,
      districtId: districtId,
      districtIds: districtIds,
      scope: scope,
    ).toSet();

    for (final election in existingElections) {
      final existingStart = election['startDate'] as DateTime?;
      final existingEnd = election['endDate'] as DateTime?;
      if (existingStart == null || existingEnd == null) continue;
      if (!electionsOverlap(
        existingStart: existingStart,
        existingEnd: existingEnd,
        newStart: newStart,
        newEnd: newEnd,
      )) {
        continue;
      }

      final existingTargets =
          (election['targetRegions'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const <String>[];
      if (existingTargets.any(newTargets.contains)) {
        return true;
      }
    }

    return false;
  }
}
