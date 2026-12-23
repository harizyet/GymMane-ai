import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/models/set_target.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/plan_share.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Routine routine;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.setUnits('kg');
    fit.sessions.clear();
    fit.applyPlan(parsePlan(jsonEncode({
      'routines': [
        {
          'name': 'MIXED',
          'exercises': [
            {
              'name': 'Banded Row',
              'rest': 60,
              'plan': [
                {'reps': 12},
                {'reps': 12},
                {'reps': 10},
              ],
            },
            {
              'name': 'Goblet Squat',
              'rest': 45,
              'plan': [
                {'reps': 10, 'weight': 20},
                {'reps': 10, 'weight': 20},
              ],
            },
            {'name': 'Hollow Body Hold', 'sets': 1, 'time': 30},
          ],
        },
      ],
    })));
    routine = fit.routines.firstWhere((r) => r.name == 'MIXED');
  });

  tearDown(() {
    if (fit.session != null) fit.saveAndExit();
    fit.sessions.clear();
  });

  LoggedSession finishMixed() {
    fit.startRoutine(routine);
    fit.setSessionReps(0, 0, 12);
    fit.toggleSet(0, 0);
    fit.setSessionReps(0, 1, 10);
    fit.toggleSet(0, 1);
    fit.setSessionReps(0, 2, 9);
    fit.toggleSet(0, 2);
    fit.setSessionWeight(1, 0, 18);
    fit.toggleSet(1, 0);
    fit.finishSession();
    return fit.sessions.last;
  }

  test('the plan survives editing the real result', () {
    fit.startRoutine(routine);
    fit.setSessionReps(0, 1, 10);
    final set = fit.session!.exercises[0].sets[1];
    expect(set.reps, 10);
    expect(set.target!.reps, 12, reason: 'the target stays at 12 while the result is 10');
    expect(fit.session!.exercises[1].sets[0].target!.weightKg, 20);
  });

  test('a band row with no planned load keeps no target load, whatever the screen prefilled', () {
    fit.startRoutine(routine);
    expect(fit.session!.exercises[0].sets[0].target!.weightKg, isNull);
  });

  test('a finished session keeps the plan, skipped sets and unlogged exercises', () {
    final entry = finishMixed();
    final row = entry.record.firstWhere((r) => r.id == entry.exercises[0].id);
    expect(row.restSec, 60);
    expect(row.sets.map((s) => s.target!.reps), [12, 12, 10]);
    expect(row.sets.every((s) => s.status == SetStatus.done), isTrue);
    expect(entry.exercises[0].sets.map((s) => s.reps), [12, 10, 9]);

    final squat = entry.record[1];
    expect(squat.restSec, 45);
    expect([for (final s in squat.sets) s.status], [SetStatus.done, SetStatus.skipped]);
    expect(squat.sets[0].target!.weightKg, 20);
    expect(entry.exercises[1].sets.single.weight, 18);

    final hold = entry.record[2];
    expect(hold.sets.single.status, SetStatus.skipped);
    expect(hold.sets.single.target!.sec, 30);
    expect(entry.exercises.length, 2, reason: 'history still lists only exercises with logged sets');
  });

  test('an extra set is marked extra and has no target', () {
    fit.startRoutine(routine);
    fit.toggleSet(0, 0);
    fit.addSet(0);
    final n = fit.session!.exercises[0].sets.length;
    fit.toggleSet(0, n - 1);
    fit.finishSession();
    final row = fit.sessions.last.record[0];
    expect(row.sets.last.status, SetStatus.extra);
    expect(row.sets.last.target, isNull);
  });

  test('editing the routine afterwards does not change past targets', () {
    final entry = finishMixed();
    fit.setPlannedSets(routine.id, routine.exerciseIds.first, []);
    expect(entry.record[0].sets.map((s) => s.target!.reps), [12, 12, 10]);
  });

  test('the record survives saving and loading the whole state', () {
    finishMixed();
    final backup = jsonDecode(jsonEncode(fit.toJson())) as Map<String, dynamic>;
    fit.resetAllData();
    fit.applyBackup(backup);
    final entry = fit.sessions.last;
    expect(entry.record.length, 3);
    expect(entry.record[1].sets[1].status, SetStatus.skipped);
    expect(entry.record[0].sets[2].target!.reps, 10);
  });

  test('a session saved without the new field still loads', () {
    final entry = finishMixed();
    final json = entry.toJson()..remove('pr');
    final old = LoggedSession.fromJson(json);
    expect(old.record, isEmpty);
    expect(old.exercises[0].sets.map((s) => s.reps), [12, 10, 9]);
  });

  test('a session without a plan writes no record', () {
    fit.startWorkout();
    fit.toggleMuscle('chest');
    fit.trainContinue();
    fit.startSession();
    fit.toggleSet(0, 0);
    fit.finishSession();
    expect(fit.sessions.last.record, isEmpty);
    expect(fit.sessions.last.toJson().containsKey('pr'), isFalse);
  });

  test('reopening a finished session brings back targets and skipped sets', () {
    final entry = finishMixed();
    fit.resumeLoggedSession(entry);
    final squat = fit.session!.exercises[1];
    expect(squat.sets.length, 2);
    expect(squat.sets[0].done, isTrue);
    expect(squat.sets[1].done, isFalse);
    expect(squat.sets[1].target!.weightKg, 20);
    fit.toggleSet(1, 1);
    fit.finishSession();
    final again = fit.sessions.last;
    expect(again.record[1].sets.map((s) => s.status), [SetStatus.done, SetStatus.done]);
  });
}
