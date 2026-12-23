import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/workout.dart';
import 'server/server_link.dart';
import 'server/state_merge.dart';

class Store {
  Store._();
  static final Store instance = Store._();

  static const _key = 'gymmane_v1';
  SharedPreferences? _prefs;

  @visibleForTesting
  void resetForTest() => _prefs = null;

  Future<void> init() async {
    final person = ServerLink.person;
    if (_prefs == null && person != null) SharedPreferences.setPrefix('flutter.$person.');
    _prefs ??= await SharedPreferences.getInstance();
    if (kIsWeb) {
      ServerLink.instance
        ..onJournal = _journal
        ..onRecovery = keepRecovery;
      await ServerLink.instance.connect();
    }
  }

  static const _journalKey = 'gymmane_journal';
  static const _recoveryKey = 'gymmane_recovery';

  /// State that was saved here but not yet confirmed by the server, with the server revision it was based on.
  void _journal(String? text, int base) {
    try {
      if (text == null) {
        _prefs?.remove(_journalKey);
      } else {
        _prefs?.setString(_journalKey, jsonEncode({'base': base, 'text': text}));
      }
    } catch (e) {
      debugPrint('Store journal failed: $e');
    }
  }

  ({String text, int base})? _readJournal() {
    final raw = _prefs?.getString(_journalKey);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw);
      if (j is Map && j['text'] is String && j['base'] is num) return (text: j['text'] as String, base: (j['base'] as num).toInt());
    } catch (_) {}
    return null;
  }

  /// Copies of local state that the server's version replaced. The newest [_recoveryKeep] stay.
  static const _recoveryKeep = 3;

  List<({DateTime at, String text})> get recoveryCopies {
    final raw = _prefs?.getString(_recoveryKey);
    if (raw == null) return const [];
    try {
      return [
        for (final e in jsonDecode(raw) as List)
          (at: DateTime.parse((e as Map)['at'] as String), text: e['text'] as String),
      ];
    } catch (_) {
      return const [];
    }
  }

  void keepRecovery(String text) {
    try {
      final all = [...recoveryCopies, (at: DateTime.now(), text: text)];
      final keep = all.length > _recoveryKeep ? all.sublist(all.length - _recoveryKeep) : all;
      _prefs?.setString(_recoveryKey, jsonEncode([for (final c in keep) {'at': c.at.toIso8601String(), 'text': c.text}]));
    } catch (e) {
      debugPrint('Store recovery failed: $e');
    }
  }

  Map<String, dynamic> load() {
    final link = ServerLink.instance;
    var raw = link.available ? link.remoteText : null;
    final unsent = _readJournal();
    if (unsent != null && link.available) {
      if (raw == null || link.rev == unsent.base) {
        raw = unsent.text;
        link.push(raw);
      } else {
        // The server moved on while this device held unsent changes: keep a copy, rescue finished workouts.
        keepRecovery(unsent.text);
        final merged = mergeLocalSessions(raw, unsent.text);
        raw = merged.text;
        if (merged.added > 0) {
          link.push(raw);
        } else {
          _journal(null, link.rev);
        }
      }
    }
    if (raw == null) {
      raw = _prefs?.getString(_key);
      if (link.available && raw != null && raw.isNotEmpty) link.push(raw);
    }
    return decodeState(raw);
  }

  static Map<String, dynamic> decodeState(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }

  String? note(String key) => _prefs?.getString('gm_$key');

  void setNote(String key, String value) => _prefs?.setString('gm_$key', value);

  Future<void> save(Map<String, dynamic> data, {Map<String, String> raw = const {}}) async {
    try {
      var text = encode(data);
      for (final e in raw.entries) {
        text = text.replaceFirst(jsonEncode(rawMark(e.key)), e.value);
      }
      final link = ServerLink.instance;
      if (link.available) {
        link.push(text);
        return;
      }
      await _prefs?.setString(_key, text);
    } catch (e) {
      debugPrint('Store.save failed: $e');
    }
  }

  static String rawMark(String tag) => '\u0000$tag\u0000';

  static String encode(Object? data) {
    try {
      return jsonEncode(data);
    } on JsonUnsupportedObjectError {
      return jsonEncode(finite(data));
    }
  }

  static Object? finite(Object? v) => switch (v) {
        double d when !d.isFinite => 0.0,
        Map m => {for (final e in m.entries) '${e.key}': finite(e.value)},
        List l => [for (final x in l) finite(x)],
        _ => v,
      };

  String exportJson(Map<String, dynamic> data) =>
      const JsonEncoder.withIndent('  ').convert(finite(data));

  String exportCsv(List<LoggedSession> sessions) {
    final rows = StringBuffer(
        'date,exercise,muscle,set,reps,weight_kg,volume_kg,est_1rm_kg,distance_km,duration_s,set_type,rpe,rir,note\n');
    final ordered = [...sessions]..sort((a, b) => a.date.compareTo(b.date));
    for (final s in ordered) {
      final day = s.date.toIso8601String().split('T').first;
      for (final e in s.exercises) {
        for (var i = 0; i < e.sets.length; i++) {
          final st = e.sets[i];
          rows.writeln([
            day,
            _csv(e.name),
            e.primary,
            i + 1,
            st.reps,
            _num(st.weight),
            _num(st.volume),
            _num(st.oneRm),
            st.km == null ? '' : _num(st.km!),
            st.sec ?? '',
            st.kind.name,
            st.rpe == null ? '' : _num(st.rpe!),
            st.rir == null ? '' : _num(st.rir!),
            _csv(st.note),
          ].join(','));
        }
      }
    }
    return rows.toString();
  }

  static String _csv(String v) =>
      v.contains(RegExp('[",\n]')) ? '"${v.replaceAll('"', '""')}"' : v;

  static String _num(double v) => v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

  Map<String, dynamic>? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw.trim());
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
