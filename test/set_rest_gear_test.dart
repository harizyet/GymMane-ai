import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/models/set_target.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/plan_share.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Fork-only" fixture from the plan: the same row with 60/75/90 s rest and blue/blue/red bands,
/// followed by another exercise. Stock 2.9.0 keeps one rest per exercise and no gear.
const _forkRow = {
  'routines': [
    {
      'name': 'FORK ROW',
      'exercises': [
        {
          'name': 'Banded Row',
          'rest': 30,
          'plan': [
            {'reps': 12, 'rest': 60, 'gear': 'blue medium'},
            {'reps': 12, 'rest': 75, 'gear': 'blue medium'},
            {'reps': 10, 'rest': 90, 'gear': 'red light'},
          ],
        },
        {'name': 'Hollow Body Hold', 'sets': 1, 'time': 30, 'rest': 45},
      ],
    },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Routine routine;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.setUnits('kg');
    fit.sessions.clear();
    fit.applyPlan(parsePlan(jsonEncode(_forkRow)));
    routine = fit.routines.firstWhere((r) => r.name == 'FORK ROW');
  });

  tearDown(() {
    if (fit.session != null) fit.saveAndExit();
    fit.sessions.clear();
  });

  List<PlannedSet> rowPlan() => routine.plan[routine.exerciseIds.first]!;

  test('import keeps per-set rest and gear', () {
    expect(rowPlan().map((p) => p.restSec), [60, 75, 90]);
    expect(rowPlan().map((p) => p.gear), ['blue medium', 'blue medium', 'red light']);
    expect(rowPlan().map((p) => p.reps), [12, 12, 10]);
    expect(routine.rest[routine.exerciseIds.first], 30, reason: 'the exercise rest is still there as the fallback');
  });

  test('a plan without these fields imports exactly as before', () {
    final plain = parsePlan('{"routines":[{"name":"PLAIN","exercises":[{"name":"Banded Row","rest":60,"plan":[{"reps":12},{"reps":10}]}]}]}');
    fit.applyPlan(plain);
    final r = fit.routines.firstWhere((r) => r.name == 'PLAIN');
    final p = r.plan[r.exerciseIds.first]!;
    expect(p.map((x) => x.restSec), [null, null]);
    expect(p.map((x) => x.gear), [null, null]);
    expect(r.rest[r.exerciseIds.first], 60);
  });

  test('export and import again loses nothing', () {
    final out = fit.exportPlanJson([routine]);
    fit.resetAllData();
    fit.applyPlan(parsePlan(out));
    final again = fit.routines.firstWhere((r) => r.name == 'FORK ROW');
    final p = again.plan[again.exerciseIds.first]!;
    expect(p.map((x) => x.restSec), [60, 75, 90]);
    expect(p.map((x) => x.gear), ['blue medium', 'blue medium', 'red light']);
    expect(again.rest[again.exerciseIds.first], 30);
  });

  test('the whole state round trip keeps them', () {
    final backup = jsonDecode(jsonEncode(fit.toJson())) as Map<String, dynamic>;
    fit.resetAllData();
    fit.applyBackup(backup);
    final r = fit.routines.firstWhere((r) => r.name == 'FORK ROW');
    final p = r.plan[r.exerciseIds.first]!;
    expect(p.map((x) => x.restSec), [60, 75, 90]);
    expect(p.map((x) => x.gear), ['blue medium', 'blue medium', 'red light']);
  });

  test('editing reps in the routine editor keeps rest and gear', () {
    final edited = rowPlan()[1].copyWith(reps: 11);
    expect(edited.restSec, 75);
    expect(edited.gear, 'blue medium');
    expect(rowPlan()[1].copyWith(clearRest: true).restSec, isNull);
  });

  test('the session uses the set rest first, then the exercise rest', () {
    fit.startRoutine(routine);
    final row = fit.session!.exercises[0].sets;
    expect(row.map((s) => s.rest), [60, 75, 90]);
    expect(row.map((s) => s.gear), ['blue medium', 'blue medium', 'red light']);
    expect(fit.session!.exercises[1].sets.single.rest, isNull, reason: 'no set rest: the exercise rest applies');
  });

  test('a finished session records planned and used gear and the rest that was planned', () {
    fit.startRoutine(routine);
    fit.toggleSet(0, 0);
    fit.toggleSet(0, 1);
    fit.session!.exercises[0].sets[2].gear = 'green heavy';
    fit.toggleSet(0, 2);
    fit.finishSession();
    final sets = fit.sessions.last.record[0].sets;
    expect(sets.map((s) => s.target!.gear), ['blue medium', 'blue medium', 'red light']);
    expect(sets.map((s) => s.gear), ['blue medium', 'blue medium', 'green heavy']);
    expect(sets.map((s) => s.target!.restSec), [60, 75, 90]);
  });

  test('reopening a finished session brings the rest and gear back', () {
    fit.startRoutine(routine);
    fit.toggleSet(0, 0);
    fit.finishSession();
    fit.resumeLoggedSession(fit.sessions.last);
    final row = fit.session!.exercises[0].sets;
    expect(row.map((s) => s.rest), [60, 75, 90]);
    expect(row[0].done, isTrue);
    expect(row[2].gear, 'red light');
  });

  test('an old backup without the fields still loads', () {
    expect(PlannedSet.fromJson({'r': 12}).restSec, isNull);
    expect(SetTarget.fromJson({'r': 12}).gear, isNull);
    expect(SetRecord.fromJson({'i': 0, 's': 'done'}).gear, isNull);
  });
}
