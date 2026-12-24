import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/catalog/exercise_catalog.dart';
import 'package:gymmane/fork/owngym_extras.dart';
import 'package:gymmane/fork/revl_catalogue.dart';
import 'package:gymmane/models/exercise.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('OwnGym-only exercises are well formed and never collide with GymMane ids or names', () {
    expect(kOwnGymExtras.length, 49, reason: '51 OwnGym-only ids minus 2 that are GymMane movements under other ids');
    final ids = {for (final e in kExercises) e.id};
    final names = {for (final e in kExercises) e.name.toLowerCase()};
    final muscles = {for (final m in kMuscles) m.id};
    for (final e in kOwnGymExtras) {
      expect(ids.add(e.id), isTrue, reason: 'duplicate id ${e.id}');
      expect(names.add(e.name.toLowerCase()), isTrue, reason: 'duplicate name ${e.name}');
      expect(e.id.startsWith('og-'), isTrue);
      expect(muscles.contains(e.primary), isTrue, reason: '${e.id} primary ${e.primary}');
      expect(e.secondary.every(muscles.contains) && !e.secondary.contains(e.primary), isTrue, reason: e.id);
      expect(kEquipment.contains(e.equipment), isTrue, reason: '${e.id} ${e.equipment}');
      expect(kDifficulties.contains(e.difficulty), isTrue);
      expect(kExerciseKinds.contains(e.kind), isTrue, reason: '${e.id} kind ${e.kind}');
      expect(e.steps.length, greaterThanOrEqualTo(4));
      expect(e.art, isEmpty, reason: 'their demonstration is the OwnGym layer');
    }
  });

  test('they appear in the library, filters and lookups alongside GymMane exercises', () async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.clearExFilters();
    expect(fit.allExercises.length, kExercises.length + kOwnGymExtras.length + kRevlExercises.length + kHyroxExercises.length + kTurfExercises.length);
    expect(fit.exerciseById('og-landmine-rotation'), isNull, reason: 'aliased to GymMane landmine-rotation');
    expect(fit.exerciseById('og-box-jump')?.name, 'Box Jump');
    expect(fit.exerciseById('SpYC0Kp')?.name, 'Dumbbell Bench Press', reason: 'GymMane exercises unchanged');
    fit.setEquipmentFilter('Kettlebell');
    expect(fit.exercisesFiltered.any((e) => e.id.startsWith('og-')), isTrue);
    fit.clearExFilters();
  });

  test('every extra has a served demonstration in the manifest', () {
    final path = Platform.environment['OWNGYM_SERVED'];
    if (path == null) return;
    final items = (jsonDecode(File('$path/manifest.json').readAsStringSync())['items'] as Map);
    for (final e in kOwnGymExtras) {
      expect(items.containsKey(e.id), isTrue, reason: e.id);
      expect(File('$path/web/anim/female/${e.id}.webp').existsSync(), isTrue);
      expect(File('$path/web/anim/male/${e.id}.webp').existsSync(), isTrue);
    }
  });
}
