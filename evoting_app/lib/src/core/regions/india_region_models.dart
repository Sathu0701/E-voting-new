class IndiaStateRegion {
  const IndiaStateRegion({
    required this.id,
    required this.name,
    required this.districts,
  });
  final String id;
  final String name;
  final List<IndiaDistrictRegion> districts;
}

class IndiaDistrictRegion {
  const IndiaDistrictRegion({required this.id, required this.name});
  final String id;
  final String name;
}

class IndiaRegionSelection {
  const IndiaRegionSelection({this.stateId, this.districtId});
  final String? stateId;
  final String? districtId;

  String? get stateRegionKey => stateId == null ? null : 'IN_$stateId';

  String? get districtRegionKey => (stateId == null || districtId == null)
      ? null
      : 'IN_${stateId}_$districtId';

  List<String> get regionKeys => [
    stateRegionKey,
    districtRegionKey,
  ].whereType<String>().toList(growable: false);
}

class ElectionScopeKeys {
  static const String country = 'IN';
  static const String state = 'state';
  static const String district = 'district';
  static const String multiDistrict = 'multi_district';
}
