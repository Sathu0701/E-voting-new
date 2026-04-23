import 'dart:convert';

import 'package:flutter/services.dart';

import '../regions/india_region_models.dart';

class IndiaRegionsService {
  static final Map<String, IndiaStateRegion> _statesById =
      <String, IndiaStateRegion>{};
  static final Map<String, String> _stateIdByName = <String, String>{};
  static final Map<String, String> _districtIdByName = <String, String>{};
  static final Map<String, IndiaDistrictRegion> _districtById =
      <String, IndiaDistrictRegion>{};
  static bool _loaded = false;

  static String _slug(String input) {
    final value = input.trim().toUpperCase().replaceAll(
      RegExp(r'[^A-Z0-9]+'),
      '_',
    );
    return value
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }

  static Future<void> load() async {
    if (_loaded) return;
    final jsonString = await rootBundle.loadString(
      'assets/data/india_states_districts.json',
    );
    final Map<String, dynamic> jsonMap =
        json.decode(jsonString) as Map<String, dynamic>;

    _statesById.clear();
    _stateIdByName.clear();
    _districtIdByName.clear();
    _districtById.clear();

    for (final entry in jsonMap.entries) {
      final stateName = entry.key.trim();
      final stateId = _slug(stateName);
      final value = entry.value;
      final List<String> districtNames;
      if (value is List) {
        districtNames = value.map((e) => e.toString().trim()).toList();
      } else if (value is String) {
        districtNames = [value.trim()];
      } else {
        districtNames = [];
      }

      final districts = districtNames
          .where((e) => e.isNotEmpty)
          .toList(growable: false)
        ..sort();

      final districtRegions = <IndiaDistrictRegion>[];
      for (final districtName in districts) {
        final districtId = _slug('${stateName}_$districtName');
        final district = IndiaDistrictRegion(
          id: districtId,
          name: districtName,
        );
        districtRegions.add(district);
        _districtIdByName['$stateId::$districtName'] = districtId;
        _districtById[districtId] = district;
      }

      _statesById[stateId] = IndiaStateRegion(
        id: stateId,
        name: stateName,
        districts: districtRegions,
      );
      _stateIdByName[stateName.toLowerCase()] = stateId;
    }

    _loaded = true;
  }

  static List<IndiaStateRegion> getStates() {
    final states = _statesById.values.toList(growable: false)
      ..sort((a, b) => a.name.compareTo(b.name));
    return states;
  }

  static IndiaStateRegion? getStateById(String stateId) => _statesById[stateId];

  static IndiaStateRegion? getStateByName(String stateName) =>
      _statesById[_stateIdByName[stateName.trim().toLowerCase()]];

  static List<IndiaDistrictRegion> getDistrictsByStateId(String stateId) {
    final districts =
        _statesById[stateId]?.districts ?? const <IndiaDistrictRegion>[];
    return districts;
  }

  static IndiaDistrictRegion? getDistrictById(String districtId) =>
      _districtById[districtId];

  static String? stateIdFromName(String stateName) =>
      _stateIdByName[stateName.trim().toLowerCase()];

  static String? districtIdFromName({
    required String stateId,
    required String districtName,
  }) {
    return _districtIdByName['$stateId::${districtName.trim()}'];
  }

  static String regionKey({required String stateId, String? districtId}) {
    if (districtId == null || districtId.isEmpty) return 'IN_$stateId';
    return 'IN_${stateId}_$districtId';
  }

  static List<String> buildTargetRegions({
    required String stateId,
    String? districtId,
    List<String> districtIds = const <String>[],
    String scope = 'district',
  }) {
    final regions = <String>['IN', 'IN_$stateId'];
    if (scope == 'district' && districtId != null && districtId.isNotEmpty) {
      regions.add(regionKey(stateId: stateId, districtId: districtId));
    }
    if (scope == 'multi_district') {
      for (final id in districtIds) {
        if (id.trim().isNotEmpty) {
          regions.add(regionKey(stateId: stateId, districtId: id.trim()));
        }
      }
    }
    return regions.toSet().toList(growable: false);
  }

  static IndiaRegionSelection selectionFromNames({
    required String? stateName,
    required String? districtName,
  }) {
    final stateId = stateName == null ? null : stateIdFromName(stateName);
    if (stateId == null) return const IndiaRegionSelection();
    final districtId = districtName == null
        ? null
        : districtIdFromName(stateId: stateId, districtName: districtName);
    return IndiaRegionSelection(stateId: stateId, districtId: districtId);
  }
}
