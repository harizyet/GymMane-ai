import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/desktop.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/screens/exercises_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // On desktop the results are a grid; no results swap in a list that shares the scroll controller.
  // Reading the offset while both are attached threw "Bad state: Too many elements" and froze the page.
  testWidgets('searching down to no results and back does not throw (desktop grid <-> empty list)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.onboarded = true;
    setAppLanguage('en');
    DesktopScope.forceWide = true;
    addTearDown(() => DesktopScope.forceWide = false);
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: AnimatedBuilder(animation: fit, builder: (_, _) => DesktopScope(wide: true, child: Scaffold(body: ExercisesScreen()))),
    ));
    await tester.pumpAndSettle();
    for (final q in ['kettlebell', 'american kettlebell', 'kettlebell swing', 'american kettlebell swing', 'kettlebell']) {
      fit.setExSearch(q);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull, reason: q);
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    fit.setExSearch('zzzz');
    await tester.pumpAndSettle();
    expect(fit.exercisesFiltered, isEmpty);
    expect(find.text(t.noExercisesFound, skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
