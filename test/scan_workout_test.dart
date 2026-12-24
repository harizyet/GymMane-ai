import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/fork/fork_strings.dart';
import 'package:gymmane/fork/scan_sheet.dart';
import 'package:gymmane/screens/start_sheet.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/fork/scan_client.dart';
import 'package:gymmane/fork/scan_models.dart';
import 'package:gymmane/models/live_session.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/server/transport.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Real REVL screens (photos transcribed by the local vision model, structured by the planner).
Map<String, dynamic> fixture(String k) => jsonDecode(File('test/fixtures/scan/$k.json').readAsStringSync()) as Map<String, dynamic>;
ScanProgramme programme(String k) => ScanProgramme.fromJson(fixture(k)['programme'] as Map<String, dynamic>);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.onboarded = true;
  });

  test('the client reads the planner reply and maps failures to kinds', () async {
    Reply ok(Object o) => Reply(200, Uint8List.fromList(utf8.encode(jsonEncode(o))), const {});
    final c = ScanClient(send: (m, p, {body, headers = const {}}) async {
      expect(p, 'planner/api/scan');
      expect(jsonDecode(utf8.decode(body!))['mime'], 'image/jpeg');
      return ok(fixture('sweat'));
    });
    final r = await c.scanImage(Uint8List.fromList([1, 2, 3]));
    expect(r.programme.title, 'SWEAT SPRINT');
    expect(r.programme.sections.map((s) => s.label), ['Warm up', 'A', 'B', 'C', 'D']);
    Future<String> kind(int status) async {
      try {
        await ScanClient(send: (m, p, {body, headers = const {}}) async => status == 0 ? const Reply.failed() : Reply(status, Uint8List(0), const {}))
            .scanImage(Uint8List(1));
      } on ScanFailure catch (e) {
        return e.kind;
      }
      return 'none';
    }
    expect(await kind(0), 'offline');
    expect(await kind(503), 'busy');
    expect(await kind(502), 'unavailable');
    final empty = ScanClient(send: (m, p, {body, headers = const {}}) async => ok({'id': 'x', 'transcript': '', 'programme': {'title': '', 'sections': []}}));
    await expectLater(empty.parseText('nothing'), throwsA(isA<ScanFailure>().having((e) => e.kind, 'kind', 'unreadable')));
  });

  test('Sweat Sprint becomes one routine, one set per round, no rest timers, and the prescription kept', () {
    final p = programme('sweat');
    final plan = p.toPlan(name: 'Sweat Sprint', group: 'Class programmes');
    expect(plan.items.length, 12);
    final bike = plan.items[4]; // A: 40/30/20 Cal Bike Erg
    expect(bike.sets, 3);
    expect(bike.mode, 'cardio');
    expect(bike.plan.every((s) => s.restSec == 0), isTrue, reason: 'class mode: the coach runs the clock');
    expect(bike.loggingNote, contains('A · 3 rounds'));
    expect(bike.loggingNote, contains('Prescribed: 20 cal (White; written 40/30/20)'));
    final press = plan.items[5];
    expect([for (final s in press.plan) s.reps], [24, 24, 24]);
    expect(press.id, 'revl-db-push-press', reason: 'the REVL catalogue resolves DB Push Press');
    expect(plan.items.first.loggingNote, contains('Programme notes:'));
    expect(plan.items.first.loggingNote, contains('Erg Pacing'));
  });

  test('40/30/20 are white/grey/black levels: lowest is white, highest black; two values use the lower for grey', () {
    final p = programme('sweat');
    String note(String lvl) {
      p.level = lvl;
      return p.toPlan(name: 'x').items[4].loggingNote;
    }

    expect(note('white'), contains('Prescribed: 20 cal (White; written 40/30/20)'));
    expect(note('grey'), contains('Prescribed: 30 cal (Grey'));
    expect(note('black'), contains('Prescribed: 40 cal (Black'));
    expect(p.hasLevels, isTrue);
    // one exercise can be set to the level actually done, whatever the programme level is
    p.level = 'black';
    final bikeItem = p.sections[1].items.first;
    bikeItem.levelPick = 'grey';
    expect(p.toPlan(name: 'x').items[4].loggingNote, contains('Prescribed: 30 cal (Grey; written 40/30/20)'));
    expect(p.toPlan(name: 'x').items[5].loggingNote, isNot(contains('Prescribed: 30')));
    // per set: black for the first round, then too much, so grey and white after that
    bikeItem.setLevels..[0] = 'black'..[1] = 'grey'..[2] = 'white';
    final planSet = p.toPlan(name: 'x').items[4];
    expect(planSet.sets, 3);
    expect(planSet.loggingNote, contains('Prescribed by set: 1) Black 40 · 2) Grey 30 · 3) White 20 cal'));
    final press2 = p.toPlan(name: 'x').items[5];
    expect(press2.sets, 3);
    // two values are an option, not levels: the level does not change them, the pick does
    final x = programme('xmas');
    x.level = 'black';
    final run = x.toPlan(name: 'x').items.firstWhere((i) => i.name == 'Run');
    expect(run.plan.first.km, 0.2, reason: 'the first value as written until the owner picks');
    var item = x.sections[1].items.firstWhere((i) => i.name == 'Run');
    expect(item.hasOptions && !item.hasLevels, isTrue);
    item.pick = 1;
    expect(x.toPlan(name: 'x').items.firstWhere((i) => i.name == 'Run').plan.first.km, 0.15);
    expect(x.toPlan(name: 'x').items.firstWhere((i) => i.name == 'Run').loggingNote, contains('chosen from 200/150'));
  });

  test('female/male level rows follow the figure setting, and "10-8-6-4" schemes become one set per round', () {
    final p = programme('engine');
    final ski = p.sections[1].items.first;
    expect(ski.amount, anyOf('25/20/15', '30/25/20'));
    p.level = 'black';
    expect(ski.levels!.length, 3);
    final b = programme('blockbuster');
    final plan = b.toPlan(name: 'Blockbuster');
    final squat = plan.items.firstWhere((i) => i.name.contains('Squat') && i.plan.length == 4);
    expect([for (final x in squat.plan) x.reps], [10, 8, 6, 4]);
    expect(squat.loggingNote, contains('Prescribed: 10-8-6-4 reps'));
    expect(squat.plan.every((x) => x.restSec == 0), isTrue);
  });

  test('the hanging core family offers V-Up as a one-tap option that reaches the plan as a ladder step', () {
    final p = programme('xmas');
    final ttb = [for (final s in p.sections) ...s.items].firstWhere((i) => i.isHangingCore && !i.hasVUp);
    expect(ttb.isHangingCore, isTrue);
    final v = fit.matchExerciseByName('V-Up')!;
    ttb.alternatives.add(ScanItem(raw: 'V-Up', name: v.name, nameRaw: 'V-Up', amount: ttb.chosenAmount, unit: ttb.unit, matchStatus: 'exact', candidates: [(id: v.id, name: v.name, score: 1.0)]));
    expect(ttb.hasVUp, isTrue);
    final item = p.toPlan(name: 'x').items.firstWhere((i) => i.name == ttb.name);
    expect(item.ladder, contains(v.name));
  });

  test('12 Days keeps the alternatives, the ladder flow and flags unclear amounts instead of guessing', () {
    final p = programme('xmas');
    final plan = p.toPlan(name: '12 Days');
    final run = plan.items.firstWhere((i) => i.name == 'Run');
    expect(run.ladder.length, 1, reason: 'the "or" option is kept as an alternative');
    expect(run.loggingNote, contains('Ladder: 1 | 2-1 | 3-2-1'));
    expect(run.plan.single.km, closeTo(0.2, 1e-9));
    final push = plan.items.firstWhere((i) => i.name.contains('Single Arm'));
    expect(push.loggingNote, contains('Check amount: 3.3'));
    final hold = plan.items.firstWhere((i) => i.name == 'Hollow Hold');
    expect(hold.plan.single.sec, 30);
  });

  test('a team AMRAP keeps every line; unconfirmed shorthand stays as the gym wrote it for new exercises', () {
    final p = programme('bday');
    final plan = p.toPlan(name: 'Birthday');
    expect(plan.items.where((i) => i.name.contains('Barbell Hang Power Clean')).length, 1);
    expect(plan.items.any((i) => i.name == 'DBall GTOS'), isTrue, reason: 'new exercise keeps the gym wording');
    expect(p.terms.map((t) => t.abbr), containsAll(['GTOS']));
    final clean = plan.items.firstWhere((i) => i.name.contains('Power Clean'));
    expect(clean.loggingNote, contains('5 rep efforts'));
    expect(plan.items.any((i) => i.loggingNote.contains('other team members')), isFalse);
  });

  test('removed lines are dropped, matched lines keep their catalogue id, and the routine can be started', () {
    final p = programme('sweat');
    p.sections[2].items[1].removed = true; // B: 16 x DBall TNG GTS
    final plan = p.toPlan(name: 'Sweat Sprint', group: 'Class programmes');
    expect(plan.items.length, 11);
    final r = fit.applyPlan([plan], copies: true);
    expect(r.routines, 1);
    expect(r.added, 11);
    final made = fit.routinesInGroup('Class programmes').single;
    fit.startRoutine(made);
    expect(fit.session, isNotNull);
    expect(fit.session!.exercises.length, 11);
    final press = fit.session!.exercises[5]; // A: 24 x DB Push Press, three rounds of 24
    expect(press.sets.length, 3);
    expect(press.sets.every((x) => x.reps == 24), isTrue);
    fit.resetAllData();
  });

  test('calorie lines carry the level amount into each set, show a Cal column, log, and round-trip', () {
    final p = programme('sweat');
    p.level = 'grey';
    final plan = p.toPlan(name: 'Sweat Sprint', group: 'Class programmes');
    expect([for (final x in plan.items[4].plan) x.cal], [30, 30, 30]);
    fit.applyPlan([plan], copies: true);
    fit.startRoutine(fit.routinesInGroup('Class programmes').single);
    final bike = fit.session!.exercises[4];
    expect(bike.sets.map((x) => x.cal).toList(), [30, 30, 30]);
    expect(bike.sets.first.target!.cal, 30, reason: 'the plan stays frozen when the owner logs something else');
    expect(fit.showsCalories(bike.id), isTrue);
    fit.setSessionCal(4, 1, 24); // set 2 was too much: 24 cal instead of 30
    expect(fit.session!.exercises[4].sets[1].cal, 24);
    expect(fit.session!.exercises[4].sets[2].cal, 24, reason: 'later undone sets follow, like distance and time do');
    final back = SessionSet.fromJson(bike.sets[1].toJson());
    expect(back.cal, 24);
    expect(back.target!.cal, 30);
    final logged = LoggedSet.fromJson(LoggedSet(0, 0, sec: 600, cal: 24).toJson());
    expect(logged.cal, 24);
    expect(fit.loggedSetLabel(logged), contains('24 cal'));
    expect(PlannedSet.fromJson(const PlannedSet(cal: 40).toJson()).cal, 40);
    fit.resetAllData();
  });

  test('an exercise that is not in the library is created with the details chosen in review, once', () {
    ScanItem find(ScanProgramme p) => [for (final s in p.sections) ...s.items].firstWhere((i) => i.name.contains('Buster'));
    final p = programme('xmas');
    final it = find(p);
    expect(it.isNew, isTrue);
    expect(p.newCount, greaterThan(0));
    it.muscle = 'shoulders';
    it.equipment = 'Other';
    it.mode = 'reps';
    fit.applyPlan([p.toPlan(name: 'Class A', group: 'Class programmes')], copies: true);
    final made = fit.customExercises.where((e) => e.name.contains('Buster')).toList();
    expect(made.length, 1);
    expect(made.single.primary, 'shoulders');
    expect(made.single.equipment, 'Other');
    // next week's class has the same exercise: it is found, not created again
    fit.applyPlan([programme('xmas').toPlan(name: 'Class B', group: 'Class programmes')], copies: true);
    expect(fit.customExercises.where((e) => e.name.contains('Buster')).length, 1);
    expect(fit.isCustom(fit.matchExerciseByName(it.name)!.id), isTrue);
    fit.resetAllData();
  });

  test('retrospective: the same programme can be logged for an earlier time without a live session clock', () {
    final plan = programme('sweat').toPlan(name: 'Sweat Sprint', group: 'Class programmes');
    fit.applyPlan([plan], copies: true);
    final r = fit.routinesInGroup('Class programmes').single;
    final day = DateTime.now().subtract(const Duration(days: 1));
    fit.startRoutine(r, on: day);
    expect(fit.session!.manual, isTrue);
    expect(fit.session!.loggedAt!.day, day.day);
    fit.resetAllData();
  });

  Reply okReply(Object o) => Reply(200, Uint8List.fromList(utf8.encode(jsonEncode(o))), const {});

  Future<BuildContext> host(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(theme: AppTheme.dark, home: Scaffold(body: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    }))));
    return ctx;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final f = find.text(text);
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('Start workout offers Scan Workout, including when logging an earlier day', (tester) async {
    final ctx = await host(tester);
    showStartSheet(ctx);
    await tester.pumpAndSettle();
    expect(find.text(ForkStrings.scanTitle), findsOneWidget);
    Navigator.of(ctx).pop();
    await tester.pumpAndSettle();
    showStartSheet(ctx, day: DateTime(2026, 1, 2));
    await tester.pumpAndSettle();
    expect(find.text(ForkStrings.scanTitle), findsOneWidget, reason: 'retrospective logging scans too');
  });

  testWidgets('scan, review, start: the programme becomes a running session', (tester) async {
    final ctx = await host(tester);
    final client = ScanClient(send: (m, p, {body, headers = const {}}) async => okReply(fixture('sweat')));
    showScanWorkoutSheet(ctx, client: client, pick: (_) async => (bytes: Uint8List.fromList([1]), mime: 'image/jpeg'));
    await tester.pumpAndSettle();
    await tapText(tester, ForkStrings.scanPhoto);
    expect(find.text('Dumbbell Push Press'), findsOneWidget);
    expect(find.textContaining('A · 3 rounds'), findsOneWidget);
    await tapText(tester, ForkStrings.scanStart);
    expect(fit.session, isNotNull);
    expect(fit.session!.exercises.length, 12);
    expect(fit.routinesInGroup(ForkStrings.scanGroup).length, 1);
    fit.resetAllData();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('log after training: pick an earlier day and the session is a manual log', (tester) async {
    final ctx = await host(tester);
    final client = ScanClient(send: (m, p, {body, headers = const {}}) async => okReply(fixture('bday')));
    showScanWorkoutSheet(ctx, day: DateTime.now().subtract(const Duration(days: 2)), client: client,
        pick: (_) async => (bytes: Uint8List.fromList([1]), mime: 'image/jpeg'));
    await tester.pumpAndSettle();
    await tapText(tester, ForkStrings.scanPhoto);
    expect(find.text(ForkStrings.scanLogAfter), findsNothing, reason: 'the day is already chosen');
    await tapText(tester, ForkStrings.scanLog);
    expect(fit.session!.manual, isTrue);
    fit.resetAllData();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });
}
