import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/server/server_link.dart';
import 'package:gymmane/services/server/state_merge.dart';
import 'package:gymmane/services/server/transport.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A stand-in for the GymMane server with the same revision rules.
class FakeServer {
  String? text;
  int rev = 0;
  bool down = false;
  int puts = 0;

  Future<Reply> send(String method, String path, {Uint8List? body, Map<String, String> headers = const {}}) async {
    if (down) return const Reply.failed();
    if (method == 'GET' && path == 'api/rev') {
      return Reply(200, Uint8List.fromList(utf8.encode(jsonEncode({'rev': rev}))), const {});
    }
    if (method == 'GET' && path == 'api/state') {
      if (text == null) return Reply(204, null, {'x-gymmane-rev': '$rev'});
      return Reply(200, Uint8List.fromList(utf8.encode(text!)), {'x-gymmane-rev': '$rev', 'content-type': 'application/json'});
    }
    if (method == 'PUT' && path == 'api/state') {
      puts++;
      final base = int.tryParse(headers['x-gymmane-base-rev'] ?? '');
      if (base != null && rev != 0 && base != rev) {
        return Reply(409, Uint8List.fromList(utf8.encode(jsonEncode({'rev': rev}))), const {});
      }
      text = utf8.decode(body!);
      rev++;
      return Reply(200, Uint8List.fromList(utf8.encode(jsonEncode({'rev': rev}))), const {});
    }
    return const Reply.failed();
  }
}

String state(List<Map<String, Object?>> sessions, {String marker = ''}) =>
    jsonEncode({'marker': marker, 'sessions': sessions});

Map<String, Object?> workout(String day, {int dur = 1800}) => {'d': '${day}T10:00:00.000', 'dur': dur, 'ex': []};

List<String> days(String? text) =>
    [for (final s in (jsonDecode(text!)['sessions'] as List)) (s['d'] as String).substring(0, 10)];

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeServer server;
  late ServerLink link;
  String? journal;
  final recovered = <String>[];
  var rescued = 0;
  var applied = <String>[];
  var sessionOpen = false;

  void connect(ServerLink l, FakeServer s, {int rev = 0, String? text}) {
    l.reset();
    l.available = true;
    l.rev = rev;
    l.remoteText = text;
    l.sender = s.send;
    l.retryStart = const Duration(milliseconds: 20);
    l.canApply = () => !sessionOpen;
    l.onJournal = (t, base) => journal = t == null ? null : jsonEncode({'base': base, 'text': t});
    l.onRecovery = recovered.add;
    l.onRescued = (n) => rescued += n;
    l.onRemote = (text, {required conflict, required fromPhone}) {
      applied.add(text);
      return true;
    };
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    server = FakeServer();
    link = ServerLink.instance;
    journal = null;
    recovered.clear();
    rescued = 0;
    applied = [];
    sessionOpen = false;
    connect(link, server);
  });

  tearDown(() => link.reset());

  group('merging sessions', () {
    test('adds only the workouts the server does not have', () {
      final remote = state([workout('2026-12-01'), workout('2026-12-03')], marker: 'remote');
      final local = state([workout('2026-12-01'), workout('2026-12-02')], marker: 'local');
      final m = mergeLocalSessions(remote, local);
      expect(m.added, 1);
      expect(days(m.text), ['2026-12-01', '2026-12-02', '2026-12-03']);
      expect(jsonDecode(m.text)['marker'], 'remote', reason: 'everything else comes from the server');
    });

    test('changes nothing when there is nothing to rescue or the text is broken', () {
      final remote = state([workout('2026-12-01')]);
      expect(mergeLocalSessions(remote, remote).text, remote);
      expect(mergeLocalSessions(remote, 'not json').added, 0);
      expect(mergeLocalSessions('nope', remote).text, 'nope');
    });
  });

  group('the journal', () {
    test('holds the unsent state and is cleared once the server has it', () async {
      link.push(state([workout('2026-12-01')]));
      expect(journal, isNotNull, reason: 'written before anything is sent');
      await settle();
      expect(server.rev, 1);
      expect(journal, isNull);
    });

    test('survives the server being unreachable and is delivered when it returns', () async {
      server.down = true;
      link.push(state([workout('2026-12-01')]));
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(journal, isNotNull, reason: 'a reload now must not lose the set');
      expect(link.online, isFalse);
      server.down = false;
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(days(server.text), ['2026-12-01']);
      expect(journal, isNull);
    });

    test('a double save sends the final state once it is acknowledged, never an older one', () async {
      link.push(state([workout('2026-12-01')]));
      link.push(state([workout('2026-12-01'), workout('2026-12-02')]));
      await settle();
      expect(days(server.text), ['2026-12-01', '2026-12-02']);
      expect(journal, isNull);
    });
  });

  group('two devices', () {
    late ServerLink other;
    setUp(() {
      other = ServerLink.instance; // same singleton: re-pointed between turns below
    });

    test('a stale device keeps a copy and rescues its workout, and the other device keeps theirs', () async {
      // both devices start from revision 1 with one workout
      server.text = state([workout('2026-12-01')]);
      server.rev = 1;
      connect(link, server, rev: 1, text: server.text);

      // device B (this one) saves a workout while device A has already saved another
      server.text = state([workout('2026-12-01'), workout('2026-12-05')], marker: 'device A');
      server.rev = 2;
      link.push(state([workout('2026-12-01'), workout('2026-12-02')], marker: 'device B'));
      await settle();

      expect(recovered.length, 1, reason: 'device B keeps a copy of what it had');
      expect(jsonDecode(recovered.single)['marker'], 'device B');
      expect(rescued, 1);
      expect(days(server.text), ['2026-12-01', '2026-12-02', '2026-12-05'], reason: 'both workouts survive on the server');
      expect(jsonDecode(server.text!)['marker'], 'device A', reason: 'the rest is the server version');
      expect(days(applied.last), ['2026-12-01', '2026-12-02', '2026-12-05'], reason: 'and device B shows them');
      expect(journal, isNull);
      expect(other, same(link));
    });

    test('a conflict with nothing to rescue still keeps the copy and takes the server state', () async {
      server.text = state([workout('2026-12-01')], marker: 'device A');
      server.rev = 2;
      connect(link, server, rev: 1, text: state([workout('2026-12-01')]));
      link.push(state([workout('2026-12-01')], marker: 'device B'));
      await settle();
      expect(recovered.length, 1);
      expect(rescued, 0);
      expect(jsonDecode(applied.last)['marker'], 'device A');
      expect(link.rev, 2);
      expect(journal, isNull);
    });

    test('while a workout is open the server state is neither taken nor overwritten', () async {
      server.text = state([workout('2026-12-01')], marker: 'device A');
      server.rev = 2;
      connect(link, server, rev: 1, text: state([workout('2026-12-01')]));
      sessionOpen = true;
      link.push(state([workout('2026-12-01'), workout('2026-12-02')], marker: 'device B'));
      await settle();
      expect(jsonDecode(server.text!)['marker'], 'device A', reason: 'device B must not overwrite device A');
      expect(applied, isEmpty, reason: 'and must not swap state under an open workout');
      expect(journal, isNotNull, reason: 'the unsent state is still held');

      sessionOpen = false;
      await link.check();
      await settle();
      expect(days(server.text), ['2026-12-01', '2026-12-02']);
      expect(rescued, 1);
      expect(journal, isNull);
    });

    test('the poll does not move the revision forward when it could not apply the state', () async {
      server.text = state([workout('2026-12-01')], marker: 'device A');
      server.rev = 5;
      connect(link, server, rev: 1, text: state([workout('2026-12-01')]));
      sessionOpen = true;
      await link.check();
      expect(link.rev, 1, reason: 'so the next save is caught as a conflict');
      expect(applied, isEmpty);
    });
  });

  group('starting the app with unsent changes', () {
    test('resends them when the server is where they were based', () async {
      SharedPreferences.setMockInitialValues({
        'flutter.gymmane_journal': jsonEncode({'base': 3, 'text': state([workout('2026-12-09')], marker: 'unsent')}),
      });
      Store.instance.resetForTest();
      await Store.instance.init();
      server.text = state([workout('2026-12-01')]);
      server.rev = 3;
      connect(link, server, rev: 3, text: server.text);
      final loaded = Store.instance.load();
      expect(loaded['marker'], 'unsent');
      await settle();
      expect(days(server.text), ['2026-12-09']);
    });

    test('keeps a copy and rescues workouts when the server moved on', () async {
      SharedPreferences.setMockInitialValues({
        'flutter.gymmane_journal': jsonEncode({'base': 3, 'text': state([workout('2026-12-01'), workout('2026-12-09')], marker: 'unsent')}),
      });
      Store.instance.resetForTest();
      await Store.instance.init();
      server.text = state([workout('2026-12-01'), workout('2026-12-04')], marker: 'newer');
      server.rev = 4;
      connect(link, server, rev: 4, text: server.text);
      final loaded = Store.instance.load();
      expect(loaded['marker'], 'newer');
      expect([for (final s in loaded['sessions'] as List) (s['d'] as String).substring(0, 10)], ['2026-12-01', '2026-12-04', '2026-12-09']);
      expect(Store.instance.recoveryCopies.length, 1);
      expect(jsonDecode(Store.instance.recoveryCopies.single.text)['marker'], 'unsent');
      await settle();
      expect(days(server.text), ['2026-12-01', '2026-12-04', '2026-12-09']);
    });

    test('only the newest recovery copies are kept', () {
      for (var i = 0; i < 5; i++) {
        Store.instance.keepRecovery(jsonEncode({'n': i}));
      }
      final copies = Store.instance.recoveryCopies;
      expect(copies.length, 3);
      expect([for (final c in copies) jsonDecode(c.text)['n']], [2, 3, 4]);
    });
  });
}
