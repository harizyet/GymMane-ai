import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/fork/owngym_extras.dart';
import 'package:gymmane/fork/revl_catalogue.dart';
import 'package:gymmane/fork/scan_models.dart';
import 'package:gymmane/models/exercise.dart';

ScanItem scan(String name) => ScanItem.fromJson({
  'name': name,
  'raw': '12 x $name',
  'match': {
    'status': 'likely',
    'candidates': [{'id': 'wrong', 'name': 'Stale suggestion', 'score': 0.8}],
  },
});

void main() {
  test('REVL overlay keeps native ids unique and all alias targets present', () {
    final ids = kWorkoutCatalogue.map((e) => e.id).toSet();
    expect(ids.length, kBuiltInExercises.length + kRevlExercises.length);
    expect(kWorkoutCatalogue.map((e) => e.name.toLowerCase()).toSet().length, ids.length);
    expect(ids, containsAll(kRevlAliases.keys));
    final muscles = kMuscles.map((m) => m.id).toSet();
    for (final e in kRevlExercises) {
      expect(muscles, containsAll([e.primary, ...e.secondary]));
      expect(e.steps, isNotEmpty);
      for (final label in [e.name, ...e.aliases]) {
        expect(scan(label).chosenId, e.id, reason: label);
      }
    }
  });

  test('existing exercise aliases and distinct variations', () {
    expect(scan('Barbell RDL').chosenId, 'wQ2c4XD');
    expect(scan('Echo Bike').chosenId, 'assault-bike');
    expect(scan('Hollow Hold').chosenId, 'hollow-body-hold');
    expect(scan('DB Push Press').chosenId, 'revl-db-push-press');
    expect(scan('Dumbbell Devils Press').chosenId, 'revl-devils-press');
    expect(scan('Strict TTB').chosenId, 'revl-strict-ttb');
    expect(scan('American Kettlebell Swing').chosenId, 'revl-american-swing');
    expect(scan('Hamstring Roller Curl').chosenId, isNull);
  });

  test('a slash prescription offers alternatives without auto-selecting', () {
    for (final line in ['Toes to Bar/TTH/Knees to Chest', 'Box Jump Over / Step Over',
        'Alternating Dumbbell/Kettlebell Hang Clean', 'Burpee Pull Up/Bar Touch',
        'Single Arm Dumbbell Overhead Forward/Walking Lunge', 'Erg Effort']) {
      final item = scan(line);
      expect(item.needsCheck, isTrue, reason: line);
      expect(item.chosenId, isNull);
      expect(item.candidates.length, greaterThanOrEqualTo(2));
    }
  });

  test('unconfirmed abbreviations preserve board text', () {
    final item = ScanItem.fromJson({
      'name': 'Dead Ball Ground to Overhead', 'name_raw': 'DBall GTOS',
      'expanded': [{'abbr': 'GTOS'}],
    });
    expect(item.chosenId, isNull);
    expect(item.name, 'DBall GTOS');
    expect(item.candidates.first.id, 'revl-dead-ball-gtoh');
  });
}
