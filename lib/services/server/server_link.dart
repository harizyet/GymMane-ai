import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'state_merge.dart';
import 'transport.dart';
import 'transport_stub.dart' if (dart.library.js_interop) 'transport_web.dart' as net;

typedef Sender = Future<Reply> Function(String method, String path, {Uint8List? body, Map<String, String> headers});

class ServerLink extends ChangeNotifier {
  ServerLink._();
  static final ServerLink instance = ServerLink._();

  bool available = false;
  bool online = true;
  int rev = 0;
  String? remoteText;
  DateTime? savedAt;

  String? _pending;
  bool _sending = false;

  /// Replaces the real network, so tests can play the server.
  Sender? sender;

  Future<Reply> _send(String method, String path, {Uint8List? body, Map<String, String> headers = const {}}) =>
      (sender ?? net.send)(method, path, body: body, headers: headers);

  /// Whether the app can take the server's state right now. Never while a workout is open.
  bool Function()? canApply;

  /// Called with the text that has not reached the server yet, and the server revision it was based on.
  /// A null text means everything was acknowledged. The store keeps it so a reload cannot lose it.
  void Function(String? text, int base)? onJournal;

  /// Called with a copy of local state that the server's version replaced.
  void Function(String text)? onRecovery;

  /// How many finished workouts were rescued from a conflict, for a message to the user.
  void Function(int sessions)? onRescued;

  int _base = 0;

  /// First wait before sending again after a failure; it doubles up to 30 seconds.
  Duration retryStart = const Duration(seconds: 2);

  @visibleForTesting
  void reset() {
    available = false;
    online = true;
    rev = 0;
    remoteText = null;
    savedAt = null;
    _pending = null;
    _sending = false;
    _base = 0;
    sender = null;
    canApply = null;
    onJournal = null;
    onRecovery = null;
    onRescued = null;
    onRemote = null;
    retryStart = const Duration(seconds: 2);
  }
  Timer? _poll;
  bool _started = false;

  /// Returns whether the state was applied.
  bool Function(String text, {required bool conflict, required bool fromPhone})? onRemote;

  bool get busy => _sending || _pending != null;

  static String? get person => kIsWeb ? net.personName : null;

  void signOut() => net.signOut();

  Future<void> connect() async {
    if (!kIsWeb || !net.transportAvailable) return;
    final r = await _send('GET', 'api/state');
    if (r.status == 204 || (r.ok && (r.headers['content-type'] ?? '').contains('json'))) {
      available = true;
      rev = int.tryParse(r.headers['x-gymmane-rev'] ?? '') ?? 0;
      remoteText = r.status == 204 ? null : utf8.decode(r.bytes ?? Uint8List(0));
    }
  }

  void start() {
    if (!available || _started) return;
    _started = true;
    _poll = Timer.periodic(const Duration(seconds: 20), (_) => check());
    net.onPageVisible(check);
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void push(String text) {
    if (!available || text == remoteText) return;
    if (_pending == null && !_sending) _base = rev;
    _pending = text;
    onJournal?.call(text, _base);
    if (!_sending) unawaited(_drain());
  }

  void _setOnline(bool v) {
    if (online == v) return;
    online = v;
    notifyListeners();
  }

  Future<void> _drain() async {
    _sending = true;
    var wait = retryStart;
    try {
      while (_pending != null) {
        final text = _pending!;
        _pending = null;
        final r = await _send('PUT', 'api/state',
            body: Uint8List.fromList(utf8.encode(text)),
            headers: {'content-type': 'application/json', 'x-gymmane-base-rev': '$rev'});
        if (r.ok) {
          _setOnline(true);
          wait = retryStart;
          try {
            rev = (jsonDecode(utf8.decode(r.bytes!))['rev'] as num).toInt();
          } catch (_) {}
          remoteText = text;
          savedAt = DateTime.now();
          if (_pending == null) {
            _base = rev;
            onJournal?.call(null, rev);
          }
          continue;
        }
        if (r.status == 409) {
          _setOnline(true);
          if (canApply?.call() == false) {
            // A workout is open: keep this state and try again when it is closed.
            _pending ??= text;
            break;
          }
          if (await _resolve(text)) continue;
          break;
        }
        _setOnline(false);
        _pending ??= text;
        await Future<void>.delayed(wait);
        wait = wait >= const Duration(seconds: 30) ? const Duration(seconds: 30) : wait * 2;
      }
    } finally {
      _sending = false;
    }
  }

  /// The server holds a newer state than the one this device built on. Keep a copy of what this device
  /// had, take the server's state, and put back any finished workouts that it does not have yet.
  Future<bool> _resolve(String local) async {
    onRecovery?.call(local);
    final r = await _send('GET', 'api/state');
    if (!r.ok || r.bytes == null) {
      _pending ??= local;
      return false;
    }
    rev = int.tryParse(r.headers['x-gymmane-rev'] ?? '') ?? rev;
    final remote = utf8.decode(r.bytes!);
    final merged = mergeLocalSessions(remote, local);
    remoteText = remote;
    final applied = onRemote?.call(merged.text, conflict: true, fromPhone: r.headers['x-gymmane-source'] == 'phone') ?? true;
    if (!applied) {
      _pending ??= local;
      return false;
    }
    if (merged.added > 0) {
      onRescued?.call(merged.added);
      _base = rev;
      push(merged.text);
      return true;
    }
    _base = rev;
    onJournal?.call(null, rev);
    return false;
  }

  Future<void> check() async {
    if (!available) return;
    if (_pending != null && !_sending) {
      unawaited(_drain());
      return;
    }
    if (busy) return;
    final r = await _send('GET', 'api/rev');
    if (!r.ok) {
      _setOnline(false);
      return;
    }
    _setOnline(true);
    try {
      final remote = (jsonDecode(utf8.decode(r.bytes!))['rev'] as num).toInt();
      if (remote > rev && canApply?.call() != false) await _pull();
    } catch (_) {}
  }

  Future<void> _pull({bool conflict = false}) async {
    final r = await _send('GET', 'api/state');
    if (!r.ok || r.bytes == null) return;
    final text = utf8.decode(r.bytes!);
    final applied = onRemote?.call(text, conflict: conflict, fromPhone: r.headers['x-gymmane-source'] == 'phone') ?? true;
    // If the app could not take this state, keep the old revision: the next save is then caught as a conflict
    // instead of silently overwriting what the other device wrote.
    if (!applied) return;
    rev = int.tryParse(r.headers['x-gymmane-rev'] ?? '') ?? rev;
    remoteText = text;
  }

  Future<Map<String, dynamic>?> _json(String method, String path) async {
    final r = await _send(method, path);
    if (!r.ok || r.bytes == null) return null;
    try {
      final v = jsonDecode(utf8.decode(r.bytes!));
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> info() => available ? _json('GET', 'api/info') : Future.value(null);

  Future<Map<String, dynamic>?> scanPhone() async {
    if (!available) return null;
    final r = await _json('POST', 'api/sync/scan');
    if (r?['imported'] == true) await check();
    return r;
  }

  Future<Map<String, dynamic>?> exportForPhone() => available ? _json('POST', 'api/sync/export') : Future.value(null);

  String mediaUrl(String name) => net.mediaUrl(name);

  Future<bool> putMedia(String name, Uint8List bytes) async {
    if (!available) return false;
    final r = await _send('PUT', 'api/media/${Uri.encodeComponent(name)}',
        body: bytes, headers: {'content-type': 'application/octet-stream'});
    return r.ok;
  }

  Future<Uint8List?> getMedia(String name) async {
    if (!available) return null;
    final r = await _send('GET', 'api/media/${Uri.encodeComponent(name)}');
    return r.ok ? r.bytes : null;
  }

  Future<Uint8List?> fetchBytes(String url) async {
    final r = await _send('GET', url);
    return r.ok ? r.bytes : null;
  }

  Future<void> deleteMedia(String name) async {
    if (!available) return;
    await _send('DELETE', 'api/media/${Uri.encodeComponent(name)}');
  }
}
