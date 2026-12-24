// Player logic against real OwnGym files. Set OWNGYM_FILES to the local archive's files directory.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/fork/owngym.dart';
import 'package:gymmane/fork/owngym_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('manifest drives lookups, paths carry hashes and the chosen figure', () {
    final og = OwnGym.instance..resetForTest();
    og.setManifestForTest({
      'v': 1,
      'items': {
        'SpYC0Kp': {'a': {'female': 'aaa', 'male': 'bbb'}, 'p': {'female': 'ccc', 'male': 'ddd'}, 'pic': 'eee'},
      },
    });
    expect(og.has('SpYC0Kp'), isTrue);
    expect(og.has('nope'), isFalse);
    expect(og.animPath('SpYC0Kp'), 'owngym/web/anim/female/SpYC0Kp.webp?v=aaa');
    expect(og.animPath('SpYC0Kp', 'male'), 'owngym/web/anim/male/SpYC0Kp.webp?v=bbb');
    expect(og.posterPath('SpYC0Kp'), 'owngym/web/poster/female/SpYC0Kp.webp?v=ccc');
    expect(og.hasPicture('SpYC0Kp'), isTrue);
    og.resetForTest();
    expect(og.has('SpYC0Kp'), isFalse, reason: 'no manifest means GymMane art is used');
  });

  final dir = Platform.environment['OWNGYM_FILES'];
  if (dir == null) {
    test('real animation (set OWNGYM_FILES)', () {}, skip: 'OWNGYM_FILES not set');
    return;
  }

  test('decodes a real animated WebP with many frames and steps, pauses and changes speed', () async {
    final bytes = File('$dir/web/anim/female/SpYC0Kp.webp').readAsBytesSync();
    final frames = (await decodeFrames(bytes))!;
    expect(frames.length, greaterThan(6), reason: 'GymMane art has 2-3 frames; OwnGym is a rendered animation');
    var changes = 0;
    final pb = DemoPlayback(frames, onChange: () => changes++);
    pb.step(1);
    expect(pb.playing, isFalse);
    expect(pb.index, 1);
    pb.step(-2);
    expect(pb.index, frames.length - 1, reason: 'wraps backwards');
    expect(pb.speed, 1);
    pb.cycleSpeed();
    expect(pb.speed, 2);
    pb.cycleSpeed();
    expect(pb.speed, 0.25);
    pb.play();
    expect(pb.playing, isTrue);
    pb.toggle();
    expect(pb.playing, isFalse);
    expect(changes, greaterThan(4));
    pb.dispose();
  });

  test('every male and female animation in the archive decodes with more than 6 frames (sample)', () async {
    final files = Directory('$dir/web/anim').listSync(recursive: true).whereType<File>().toList()..sort((a, b) => a.path.compareTo(b.path));
    for (final f in files.where((f) => files.indexOf(f) % 25 == 0)) {
      final frames = await decodeFrames(f.readAsBytesSync());
      expect(frames, isNotNull, reason: f.path);
      expect(frames!.length, greaterThan(6), reason: f.path);
    }
  });

  test('a corrupt file decodes to null, not an exception', () async {
    expect(await decodeFrames(File('$dir/../exercises.json').readAsBytesSync()), isNull);
  });
}
