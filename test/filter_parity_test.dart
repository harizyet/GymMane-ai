// The library filter and the planner catalogue must return the same ids for the same filters.
// Set PLANNER_PARITY to the planner's fixtures_parity/filters.json; skipped otherwise.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.clearExFilters();
  });

  test('multi-select equipment toggles and resets', () {
    fit.setEquipmentFilter('Band');
    fit.setEquipmentFilter('Dumbbell');
    expect(fit.exEquipmentSet, {'Band', 'Dumbbell'});
    expect(fit.exercisesFiltered.every((e) => const {'Band', 'Dumbbell'}.contains(e.equipment)), isTrue);
    fit.setEquipmentFilter('Band');
    expect(fit.exEquipmentSet, {'Dumbbell'});
    fit.clearExFilters();
    expect(fit.exEquipmentSet, isEmpty);
    expect(fit.exercisesFiltered.length, greaterThan(500));
  });

  test('no-gear toggle clears equipment selections', () {
    fit.setEquipmentFilter('Band');
    fit.toggleNoGearFilter();
    expect(fit.exEquipmentSet, isEmpty);
    fit.setEquipmentFilter('Band');
    expect(fit.exNoGearOnly, isFalse);
  });

  final path = Platform.environment['PLANNER_PARITY'];
  if (path == null) {
    test('planner parity (set PLANNER_PARITY)', () {}, skip: 'PLANNER_PARITY not set');
    return;
  }
  for (final k in (jsonDecode(File(path).readAsStringSync()) as List)) {
    test('parity: ${k['name']}', () {
      fit.clearExFilters();
      for (final e in (k['equipment'] as List? ?? const [])) {
        fit.setEquipmentFilter(e as String);
      }
      if (k['zone'] != null) fit.setZoneFilter(k['zone'] as String);
      if (k['muscle'] != null) fit.exMuscleFilter = k['muscle'] as String;
      final got = fit.exercisesFiltered.map((e) => e.id).toSet();
      final want = (k['ids'] as List).cast<String>().toSet();
      expect(got.difference(want), isEmpty, reason: 'only in app');
      expect(want.difference(got), isEmpty, reason: 'only in planner');
    });
  }
}
