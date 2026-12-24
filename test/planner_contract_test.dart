// Round-trips the planner's synthetic fixtures through the real plan parser and routine model.
// Set PLANNER_FIXTURES to the planner's fixtures directory; skipped otherwise.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/plan_share.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final dir = Platform.environment['PLANNER_FIXTURES'];
  if (dir == null) {
    test('planner contract (set PLANNER_FIXTURES)', () {}, skip: 'PLANNER_FIXTURES not set');
    return;
  }
  for (final f in Directory(dir).listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
    final fx = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    final name = f.uri.pathSegments.last;
    test('contract: $name', () async {
      SharedPreferences.setMockInitialValues({});
      await Store.instance.init();
      fit.resetAllData();
      fit.setUnits('kg');
      final res = fit.importPlan(jsonEncode(fx['plan']));
      expect(res.readable, isTrue);
      expect(res.missed, isEmpty, reason: 'every planner id must resolve');
      final routine = fit.routines.firstWhere((r) => r.name == (fx['plan']['routines'][0]['name'] as String));
      final expectEx = fx['expect'] as List;
      expect(routine.exerciseIds, [for (final e in expectEx) e['id']]);
      for (final e in expectEx) {
        final sets = routine.plan[e['id']]!;
        final want = e['sets'] as List;
        expect(sets.length, want.length, reason: e['id']);
        for (var i = 0; i < want.length; i++) {
          expect(sets[i].reps, want[i]['reps'], reason: '${e['id']} reps $i');
          expect(sets[i].sec, want[i]['sec'], reason: '${e['id']} sec $i');
          expect(sets[i].restSec, want[i]['rest'], reason: '${e['id']} rest $i');
          expect(sets[i].gear, want[i]['gear'], reason: '${e['id']} gear $i');
        }
      }
      // Re-export and re-import keeps the same targets (fork) or the stock subset.
      final out = fit.exportPlanJson([routine]);
      fit.resetAllData();
      fit.setUnits('kg');
      expect(fit.importPlan(out).missed, isEmpty);
      final again = fit.routines.firstWhere((r) => r.name == routine.name);
      for (final e in expectEx) {
        final want = e['sets'] as List;
        final got = again.plan[e['id']]!;
        for (var i = 0; i < want.length; i++) {
          expect(got[i].reps, want[i]['reps']);
          expect(got[i].sec, want[i]['sec']);
          expect(got[i].restSec, want[i]['rest']);
          expect(got[i].gear, want[i]['gear']);
        }
      }
    });
  }
}
