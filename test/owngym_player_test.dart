// Player logic against real OwnGym files. Set OWNGYM_FILES to the local archive's files directory.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/fork/owngym.dart';
import 'package:gymmane/fork/owngym_player.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    og.setManifestForTest({'v': 1, 'items': {'tuck-front-lever': {'s': 'og-tuck-front-lever', 'a': {'female': 'x', 'male': 'y'}, 'p': {'female': 'z', 'male': 'w'}}}});
    expect(og.animPath('tuck-front-lever'), 'owngym/web/anim/female/og-tuck-front-lever.webp?v=x',
        reason: 'same movement under another id: GymMane id in the app, OwnGym id on disk');
    og.resetForTest();
    expect(og.has('SpYC0Kp'), isFalse, reason: 'no manifest means GymMane art is used');
  });

  test('defaults persist per device and the master switch falls back to GymMane art', () async {
    SharedPreferences.setMockInitialValues({});
    final og = OwnGym.instance..resetForTest();
    og.setManifestForTest({'v': 1, 'items': {'SpYC0Kp': {'a': {'female': 'a', 'male': 'b'}, 'p': {'female': 'c', 'male': 'd'}}}});
    await og.setFigure('male');
    await og.setAutoplay(false);
    await og.setDefaultSpeed(0.5);
    expect(og.has('SpYC0Kp'), isTrue);
    await og.setEnabled(false);
    expect(og.has('SpYC0Kp'), isFalse, reason: 'switched off: ExerciseMedia uses GymMane art');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('og_figure'), 'male');
    expect(prefs.getBool('og_autoplay'), isFalse);
    expect(prefs.getDouble('og_speed'), 0.5);
    expect(prefs.getBool('og_enabled'), isFalse);
    await og.setDefaultSpeed(3); // not an offered speed: ignored
    expect(og.defaultSpeed, 0.5);
    og.resetForTest();
    await og.ensureLoaded(); // reloads the saved defaults (no manifest on the test host)
    expect(og.figure.value, 'male');
    expect(og.autoplay, isFalse);
    expect(og.defaultSpeed, 0.5);
    expect(og.enabled, isFalse);
    og.resetForTest();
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
