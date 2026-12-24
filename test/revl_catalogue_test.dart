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
    'candidates': [
      {'id': 'wrong', 'name': 'Stale suggestion', 'score': 0.8},
    ],
  },
});

void main() {
  test('ENGINE Singapore keeps different implements and standards distinct', () {
    const labels = {
      'Turf Engine Run': 'outdoor-run',
      'C2 ski': 'skierg',
      'Sandbag to shoulder': 'turf-sandbag-to-shoulder',
      'C2 bike': 'turf-bikeerg',
      'OH plate lunge': 'turf-oh-plate-lunge',
      "DB Farmer’s Carry": 'turf-db-farmer-carry',
      'C2 row': 'rowing',
      'Line-facing burpees': 'turf-line-facing-burpee',
      'Burpee': 'burpee',
      'Alt Db snatch': 'revl-alt-db-snatch',
      'Assault bike': 'assault-bike',
    };
    for (final entry in labels.entries) {
      expect(scan(entry.key).chosenId, entry.value, reason: entry.key);
    }
    final box = scan('Box jump / step overs');
    expect(box.chosenId, isNull);
    expect(box.candidates.map((e) => e.id), ['revl-box-jump-over', 'revl-box-step-over']);
  });

  test('HYROX station names share history with existing exercises', () {
    const labels = {
      'HYROX Run': 'outdoor-run',
      'HYROX SkiErg': 'skierg',
      'HYROX Sled Push': 'og-sled-push',
      'HYROX Sled Pull': 'hyrox-sled-pull',
      'BBJ': 'hyrox-burpee-broad-jump',
      'RowErg': 'rowing',
      "HYROX Farmer's Carry": 'kettlebell-farmer-carry',
      'Sandbag Lunges': 'hyrox-sandbag-lunge',
      'HYROX Wall Balls': 'revl-wall-ball',
    };
    for (final entry in labels.entries) {
      expect(scan(entry.key).chosenId, entry.value, reason: entry.key);
    }
    expect(revlScanMatch('BBJ', uncertain: true)?['status'], 'maybe');
  });

  test('REVL overlay keeps native ids unique and all alias targets present', () {
    final ids = kWorkoutCatalogue.map((e) => e.id).toSet();
    expect(ids.length, kBuiltInExercises.length + kRevlExercises.length + kHyroxExercises.length + kTurfExercises.length);
    expect(kWorkoutCatalogue.map((e) => e.name.toLowerCase()).toSet().length, ids.length);
    expect(ids, containsAll(kRevlAliases.keys));
    final muscles = kMuscles.map((m) => m.id).toSet();
    for (final e in [...kRevlExercises, ...kHyroxExercises, ...kTurfExercises]) {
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

  test('Toes to Hips is its own exercise and every REVL movement has a provenance level', () {
    expect(scan('TTH').chosenId, 'revl-toes-to-hips');
    expect(scan('Toes to Hips').chosenId, 'revl-toes-to-hips');
    expect(revlProvenance('revl-toes-to-hips'), RevlProvenance.official);
    for (final e in kRevlExercises) {
      expect(e.steps.length, greaterThanOrEqualTo(4), reason: e.id);
      expect(kRevlProvenance.containsKey(e.id) || revlProvenance(e.id) == RevlProvenance.synthesised, isTrue);
    }
    expect(
      scan('Toes to Bar/TTH/Knees to Chest').candidates.map((c) => c.id),
      containsAll(['revl-ttb', 'revl-toes-to-hips', 'uWpxD4v']),
    );
  });

  test('a slash prescription offers alternatives without auto-selecting', () {
    for (final line in [
      'Toes to Bar/TTH/Knees to Chest',
      'Box Jump Over / Step Over',
      'Alternating Dumbbell/Kettlebell Hang Clean',
      'Burpee Pull Up/Bar Touch',
      'Single Arm Dumbbell Overhead Forward/Walking Lunge',
      'Erg Effort',
    ]) {
      final item = scan(line);
      expect(item.needsCheck, isTrue, reason: line);
      expect(item.chosenId, isNull);
      expect(item.candidates.length, greaterThanOrEqualTo(2));
    }
  });

  test('unconfirmed abbreviations preserve board text', () {
    final item = ScanItem.fromJson({
      'name': 'Dead Ball Ground to Overhead',
      'name_raw': 'DBall GTOS',
      'expanded': [
        {'abbr': 'GTOS'},
      ],
    });
    expect(item.chosenId, isNull);
    expect(item.name, 'DBall GTOS');
    expect(item.candidates.first.id, 'revl-dead-ball-gtoh');
  });
}
