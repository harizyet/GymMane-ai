import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/fork/ai_suggestion_sheet.dart';
import 'package:gymmane/fork/fork_strings.dart';
import 'package:gymmane/fork/planner_client.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/place.dart';
import 'package:gymmane/screens/start_sheet.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/server/transport.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

Reply _json(Object o) => Reply(200, Uint8List.fromList(utf8.encode(jsonEncode(o))), const {});

List<dynamic> sentInventory = [];
Map<String, dynamic> sentConstraints = {};

PlannerClient _fake({bool acceptFails = false}) => PlannerClient(send: (m, p, {body, headers = const {}}) async {
      if (body != null && p.endsWith('/drafts')) sentConstraints = jsonDecode(utf8.decode(body))['constraints'] as Map<String, dynamic>;
      if (body != null && p.endsWith('/drafts')) sentInventory = jsonDecode(utf8.decode(body))['constraints']['inventory'] as List;
      if (p.endsWith('/accept')) {
        if (acceptFails) return const Reply.failed();
        return _json({'plan': {'routines': [{'name': 'Day 1', 'exercises': [
          {'name': 'Push-up', 'sets': [{'reps': 10}, {'reps': 10}]},
          {'name': 'Plank', 'sets': [{'sec': 30}]},
        ]}]}});
      }
      return _json({'id': 'd1', 'state': 'ready', 'violations': [], 'goal': {'event': 'HYROX', 'weeks': 12, 'phase': 'base'}, 'adjusted': ['Day 1: shortened from 51 to 44 min to fit the 45 min cap'], 'preview': {'days': [
        {'name': 'Day 1', 'estimate': {'total_s': 900}, 'exercises': [
          {'name': 'Push-up', 'rationale': 'Builds the pushing base for sled work', 'sets': [{'reps': 10}, {'reps': 10}]},
          {'name': 'Plank', 'sets': [{'sec': 30}]},
        ]}]}});
    });

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.onboarded = true;
    setAppLanguage('en');
  });

  Future<void> host(WidgetTester tester, Widget Function(BuildContext) open) async {
    if (tester.view.physicalSize.height < 1000) {
      await tester.binding.setSurfaceSize(const Size(400, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
    }
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(body: Builder(builder: open)),
    ));
  }

  testWidgets('Start a workout offers AI Suggestion, but not when logging a past day', (tester) async {
    late BuildContext ctx;
    await host(tester, (c) {
      ctx = c;
      return const SizedBox();
    });
    showStartSheet(ctx);
    await tester.pumpAndSettle();
    expect(find.text(ForkStrings.aiSuggestion), findsOneWidget);
    Navigator.of(ctx).pop();
    await tester.pumpAndSettle();
    showStartSheet(ctx, day: DateTime(2026, 1, 2));
    await tester.pumpAndSettle();
    expect(find.text(ForkStrings.aiSuggestion), findsNothing);
  });

  testWidgets('the goal is sent to the planner, remembered, and the draft says what it was built for', (tester) async {
    SharedPreferences.setMockInitialValues({});
    sentConstraints = {};
    await tester.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await host(tester, (c) => TextButton(onPressed: () => showAiSuggestionSheet(c, client: _fake()), child: const Text('open')));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), "  I'm training for HYROX which is in 12 weeks ");
    final pill = tester.widget<Pill>(find.ancestor(of: find.text(ForkStrings.aiGenerate), matching: find.byType(Pill)));
    pill.onTap();
    await tester.pumpAndSettle();
    expect(sentConstraints['goal'], "I'm training for HYROX which is in 12 weeks");
    expect(find.text(ForkStrings.aiBuiltFor('HYROX · 12 weeks out · base')), findsOneWidget);
    expect(find.text('Builds the pushing base for sled work'), findsOneWidget);
    expect(find.textContaining('shortened from 51 to 44 min'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('ai_goal'), "I'm training for HYROX which is in 12 weeks");
    // reopening remembers it
    Navigator.of(tester.element(find.byType(AiSuggestionSheet))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text("I'm training for HYROX which is in 12 weeks"), findsOneWidget);
  });

  test('no goal means no goal field, and a long one is cut to the planner limit', () async {
    final seen = <Map<String, dynamic>>[];
    final c = PlannerClient(send: (m, p, {body, headers = const {}}) async {
      seen.add(jsonDecode(utf8.decode(body!))['constraints'] as Map<String, dynamic>);
      return _json({'id': 'd', 'state': 'ready', 'violations': [], 'preview': {'days': []}});
    });
    await c.generate(minutes: 30, sessions: 1, place: null, goal: '   ');
    await c.generate(minutes: 30, sessions: 1, place: null, goal: 'x' * 400);
    expect(seen[0].containsKey('goal'), isFalse);
    expect((seen[1]['goal'] as String).length, 300);
  });

  testWidgets('generate, then start: a routine is saved in the AI folder and the session runs', (tester) async {
    late BuildContext ctx;
    await host(tester, (c) {
      ctx = c;
      return const SizedBox();
    });
    showAiSuggestionSheet(ctx, client: _fake());
    await tester.pumpAndSettle();
    await tap(tester, find.text(ForkStrings.aiGenerate));
    await tester.pumpAndSettle();
    expect(find.text('• Push-up 2×10'), findsOneWidget);
    await tap(tester, find.text(ForkStrings.aiStart));
    await tester.pumpAndSettle();
    final made = fit.routinesInGroup(ForkStrings.aiSuggestionGroup);
    expect(made.length, 1);
    expect(fit.session, isNotNull);
    expect(fit.session!.routineId, made.single.id);
    expect(fit.session!.exercises.map((e) => e.name), containsAll(['Push-up', 'Plank']));
    expect(fit.weeklyPlan.values, isEmpty, reason: 'nothing is scheduled');
    expect(fit.routines.length, 1, reason: 'exactly one routine written');
    fit.resetAllData(); // stops the session timer
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a failed accept starts nothing and writes nothing', (tester) async {
    late BuildContext ctx;
    await host(tester, (c) {
      ctx = c;
      return const SizedBox();
    });
    showAiSuggestionSheet(ctx, client: _fake(acceptFails: true));
    await tester.pumpAndSettle();
    await tap(tester, find.text(ForkStrings.aiGenerate));
    await tester.pumpAndSettle();
    await tap(tester, find.text(ForkStrings.aiStart));
    await tester.pumpAndSettle();
    expect(fit.session, isNull);
    expect(fit.routines, isEmpty);
    expect(find.text(ForkStrings.aiUnavailable), findsOneWidget);
  });

  testWidgets('you choose where you are; it is used for the request and the app place is untouched', (tester) async {
    fit.places.addAll([
      GymPlace(id: 'h', name: 'Home', equipment: {'Bodyweight', 'Band'}),
      GymPlace(id: 'g', name: 'Big Gym', equipment: {'Bodyweight', 'Barbell', 'Cable'}),
    ]);
    fit.setActivePlace('h');
    late BuildContext ctx;
    await host(tester, (c) {
      ctx = c;
      return const SizedBox();
    });
    showAiSuggestionSheet(ctx, client: _fake());
    await tester.pumpAndSettle();
    await tap(tester, find.text('Big Gym'));
    await tester.pumpAndSettle();
    await tap(tester, find.text(ForkStrings.aiGenerate));
    await tester.pumpAndSettle();
    expect(sentInventory.map((e) => e['equipment']).toSet(), {'Barbell', 'Cable'});
    await tap(tester, find.text(ForkStrings.aiBodyweightOnly));
    await tester.pumpAndSettle();
    expect(find.text(ForkStrings.aiStart), findsNothing, reason: 'changing place clears the old draft');
    await tap(tester, find.text(ForkStrings.aiGenerate));
    await tester.pumpAndSettle();
    expect(sentInventory, isEmpty);
    expect(fit.activePlace?.id, 'h');
  });

  testWidgets('with no saved places you can still say what equipment you have', (tester) async {
    expect(fit.places, isEmpty);
    late BuildContext ctx;
    await host(tester, (c) {
      ctx = c;
      return const SizedBox();
    });
    showAiSuggestionSheet(ctx, client: _fake());
    await tester.pumpAndSettle();
    await tap(tester, find.text('Kettlebell'));
    await tap(tester, find.text('Band'));
    await tester.pumpAndSettle();
    await tap(tester, find.text(ForkStrings.aiGenerate));
    await tester.pumpAndSettle();
    expect(sentInventory.map((e) => e['equipment']).toSet(), {'Kettlebell', 'Band'});
    await tap(tester, find.text(ForkStrings.aiFullGym));
    await tester.pumpAndSettle();
    await tap(tester, find.text(ForkStrings.aiGenerate));
    await tester.pumpAndSettle();
    expect(sentInventory.map((e) => e['equipment']).toSet(), containsAll(['Barbell', 'Cable', 'Machine']));
    expect(sentInventory.any((e) => e['equipment'] == 'Bodyweight'), isFalse);
  });
}
