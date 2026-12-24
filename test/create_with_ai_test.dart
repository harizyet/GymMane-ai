import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/fork/planner_client.dart';
import 'package:gymmane/models/place.dart';
import 'package:gymmane/services/server/transport.dart';

Reply _json(Object o, [int status = 200]) =>
    Reply(status, Uint8List.fromList(utf8.encode(jsonEncode(o))), const {});

void main() {
  test('request carries place inventory and forbids, and the planner contract fields', () async {
    String? sentPath;
    Map<String, dynamic>? sent;
    final c = PlannerClient(send: (m, p, {body, headers = const {}}) async {
      sentPath = p;
      sent = jsonDecode(utf8.decode(body!)) as Map<String, dynamic>;
      return _json({'id': 'x', 'state': 'ready', 'violations': [], 'preview': {'days': [
        {'name': 'Day 1', 'estimate': {'total_s': 1500}, 'exercises': [
          {'name': 'Push-up', 'sets': [{'reps': 10}, {'reps': 10}]},
          {'name': 'Plank', 'sets': [{'sec': 30}]},
        ]}]}});
    });
    final place = GymPlace(id: 'p', name: 'Hotel', equipment: {'Bodyweight', 'Dumbbell', 'Band'});
    final d = await c.generate(minutes: 25, sessions: 1, place: place, noAnchors: true, noOverhead: true);
    expect(sentPath, 'planner/api/ai/drafts');
    final k = sent!['constraints'] as Map<String, dynamic>;
    expect(k['minutes_per_session'], 25);
    expect(k['forbid'], ['anchor', 'overhead']);
    expect((k['inventory'] as List).map((e) => e['equipment']).toSet(), {'Dumbbell', 'Band'});
    expect((k['inventory'] as List).firstWhere((e) => e['equipment'] == 'Dumbbell')['qty'], 2);
    expect(d.ready, isTrue);
    expect(d.days.single.exercises, ['Push-up 2×10', 'Plank 1×30 s']);
    expect(d.days.single.minutes, 25);
  });

  test('no place means bodyweight only; failures map to states without throwing', () async {
    expect(PlannerClient.inventoryOf(null), isEmpty);
    final offline = await PlannerClient(send: (m, p, {body, headers = const {}}) async => const Reply.failed())
        .generate(minutes: 20, sessions: 1, place: null);
    expect(offline.state, 'offline');
    final missing = await PlannerClient(send: (m, p, {body, headers = const {}}) async => Reply(404, Uint8List(0), const {}))
        .generate(minutes: 20, sessions: 1, place: null);
    expect(missing.state, 'unavailable');
    final invalid = await PlannerClient(send: (m, p, {body, headers = const {}}) async =>
            _json({'id': 'i', 'state': 'invalid', 'violations': [{'detail': 'bad'}], 'preview': null}))
        .generate(minutes: 20, sessions: 1, place: null);
    expect(invalid.ready, isFalse);
    expect(invalid.violations, ['bad']);
  });

  test('accept returns the plan json for the normal import sheet', () async {
    final c = PlannerClient(send: (m, p, {body, headers = const {}}) async {
      expect(p, 'planner/api/ai/drafts/abc/accept');
      expect(jsonDecode(utf8.decode(body!))['target'], 'fork');
      return _json({'plan': {'routines': [{'name': 'AI'}]}});
    });
    final r = await c.accept('abc');
    expect(jsonDecode(r.plan!)['routines'][0]['name'], 'AI');
  });
}
