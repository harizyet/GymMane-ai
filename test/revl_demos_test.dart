// REVL demonstration layer: manifest lookups, the shared on/off switch, and (with REVL_FILES set to the served
// tree's revl directory) the real frames of every movement decode.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/fork/owngym.dart';
import 'package:gymmane/fork/owngym_player.dart';
import 'package:gymmane/fork/revl_catalogue.dart';
import 'package:gymmane/fork/revl_demos.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('manifest drives lookups, paths carry hashes, and the OwnGym switch turns it off', () {
    final r = RevlDemos.instance..resetForTest();
    final og = OwnGym.instance..resetForTest();
    r.setManifestForTest({
      'v': 1,
      'items': {
        'revl-wall-ball': {
          'f': [
            {'p': 'frames/revl-wall-ball-1.webp', 'v': 'aaa'},
            {'p': 'frames/revl-wall-ball-2.webp', 'v': 'bbb'},
          ],
          'ph': ['Squat', 'Throw to target'],
          'n': '',
        },
      },
    });
    expect(r.has('revl-wall-ball'), isTrue);
    expect(r.has('burpee'), isFalse);
    expect(r.framePaths('revl-wall-ball'), ['owngym/revl/frames/revl-wall-ball-1.webp?v=aaa', 'owngym/revl/frames/revl-wall-ball-2.webp?v=bbb']);
    expect(r.phases('revl-wall-ball'), ['Squat', 'Throw to target']);
    og.enabled = false;
    expect(r.has('revl-wall-ball'), isFalse, reason: 'demonstrations off: GymMane art is used');
    og.resetForTest();
    r.resetForTest();
    expect(r.has('revl-wall-ball'), isFalse, reason: 'no manifest means the normal art');
  });

  test('bundled race guides load without a server and coexist with hosted guides', () async {
    final r = RevlDemos.instance..resetForTest();
    addTearDown(r.resetForTest);
    await r.ensureLoaded();
    final ids = {'og-sled-push', for (final e in [...kHyroxExercises, ...kTurfExercises]) e.id};
    expect(r.count, ids.length);
    r.setManifestForTest({'items': {'revl-wall-ball': <String, dynamic>{}}});
    expect(r.count, ids.length + 1);
    for (final id in ids) {
      expect(r.has(id), isTrue, reason: id);
      final paths = r.framePaths(id);
      expect(paths, hasLength(4));
      expect(r.phases(id), hasLength(paths.length));
      expect(r.note(id), isNotEmpty);
      for (final path in paths) {
        final frames = await decodeFrames((await rootBundle.load(path)).buffer.asUint8List());
        expect(frames, isNotNull, reason: path);
      }
    }
  });

  final dir = Platform.environment['REVL_FILES'];
  if (dir == null) {
    test('real frames (set REVL_FILES to run)', () {}, skip: 'REVL_FILES not set');
  } else {
    test('every REVL catalogue movement has frames that decode, with one phase label per frame', () async {
      final m = jsonDecode(File('$dir/manifest.json').readAsStringSync()) as Map<String, dynamic>;
      final r = RevlDemos.instance..resetForTest();
      r.setManifestForTest(m);
      // Toes to Hips was added after the illustration set; it keeps GymMane's art until a set arrives.
      final ids = {for (final e in kRevlExercises) e.id}..remove('revl-toes-to-hips');
      expect(r.count, ids.length);
      for (final id in ids) {
        expect(r.has(id), isTrue, reason: id);
        final paths = r.framePaths(id);
        expect(paths.length, inInclusiveRange(2, 3), reason: id);
        expect(r.phases(id).length, paths.length, reason: id);
        for (final p in paths) {
          final file = File('$dir/${p.substring('owngym/revl/'.length).split('?').first}');
          final frames = await decodeFrames(await file.readAsBytes());
          expect(frames, isNotNull, reason: p);
        }
      }
      r.resetForTest();
    });
  }
}
