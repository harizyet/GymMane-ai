// Exports the built-in catalogue for the planner. Run:
//   CATALOGUE_OUT=/path/catalogue.json flutter test tool/export_catalogue_test.dart
// Only catalogue data (no personal data) is written.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/fork/revl_catalogue.dart';

void main() {
  test('export catalogue', () {
    final out = Platform.environment['CATALOGUE_OUT'];
    if (out == null) return;
    final rows = [
      for (final e in kWorkoutCatalogue)
        {
          'id': e.id,
          'name': e.name,
          'primary': e.primary,
          'secondary': e.secondary,
          'equipment': e.equipment,
          'difficulty': e.difficulty,
          'mode': e.mode,
          'kind': e.kind,
          'aliases': e.aliases,
        }
    ];
    File(out).writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'schema': 1,
      'source': 'GymMane built-in catalogue plus OwnGym, REVL, HYROX and Turf ENGINE additions',
      'count': rows.length,
      'exercises': rows,
    }));
  });
}
