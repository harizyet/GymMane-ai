import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'media_fetch.dart';

/// OwnGym demonstration layer. A manifest served by the same host lists the exercises that have an
/// approved demonstration and a content hash for each file. Nothing is requested from OwnGym at runtime:
/// the files are an independent local archive (CC BY 4.0, "OwnGym exercise library").
/// With no manifest (stock server, offline first load) every lookup misses and GymMane's art is used.
class OwnGym {
  OwnGym._();
  static final OwnGym instance = OwnGym._();

  static const base = 'owngym';
  static const attribution = 'OwnGym exercise library · CC BY 4.0';

  final ValueNotifier<int> revision = ValueNotifier(0);
  final ValueNotifier<String> figure = ValueNotifier('female');
  /// Device-local defaults, kept in the browser's storage: OwnGym demos on/off, start playing, speed.
  bool enabled = true;
  bool autoplay = true;
  double defaultSpeed = 1;
  Map<String, Map<String, dynamic>> _items = const {};
  Future<void>? _loading;
  bool loaded = false;

  @visibleForTesting
  void setManifestForTest(Map<String, dynamic> manifest) => _parse(manifest);

  @visibleForTesting
  void resetForTest() {
    _items = const {};
    _loading = null;
    loaded = false;
    figure.value = 'female';
    enabled = true;
    autoplay = true;
    defaultSpeed = 1;
  }

  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final f = prefs.getString('og_figure');
      if (f == 'female' || f == 'male') figure.value = f!;
      enabled = prefs.getBool('og_enabled') ?? true;
      autoplay = prefs.getBool('og_autoplay') ?? true;
      final sp = prefs.getDouble('og_speed');
      if (sp != null && const [0.25, 0.5, 1.0, 2.0].contains(sp)) defaultSpeed = sp;
    } catch (_) {}
    final bytes = await fetchCached('$base/manifest.json');
    if (bytes != null) {
      try {
        _parse(jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>);
      } catch (_) {}
    }
    loaded = true;
    revision.value++;
  }

  void _parse(Map<String, dynamic> m) {
    final items = m['items'];
    if (items is! Map) return;
    _items = {for (final e in items.entries) e.key as String: Map<String, dynamic>.from(e.value as Map)};
    loaded = true;
  }

  bool has(String id) => enabled && _items.containsKey(id);
  int get count => _items.length;

  bool hasPicture(String id) => _items[id]?['pic'] != null;

  Future<void> setEnabled(bool v) => _setPref('og_enabled', v, () => enabled = v);
  Future<void> setAutoplay(bool v) => _setPref('og_autoplay', v, () => autoplay = v);
  Future<void> setDefaultSpeed(double v) async {
    if (!const [0.25, 0.5, 1.0, 2.0].contains(v)) return;
    defaultSpeed = v;
    revision.value++;
    try {
      (await SharedPreferences.getInstance()).setDouble('og_speed', v);
    } catch (_) {}
  }

  Future<void> _setPref(String key, bool v, void Function() apply) async {
    apply();
    revision.value++;
    try {
      (await SharedPreferences.getInstance()).setBool(key, v);
    } catch (_) {}
  }

  Future<void> setFigure(String f) async {
    if (f != 'female' && f != 'male') return;
    figure.value = f;
    try {
      (await SharedPreferences.getInstance()).setString('og_figure', f);
    } catch (_) {}
  }

  String _src(String id) => (_items[id]?['s'] as String?) ?? id; // file id when it differs from GymMane's

  String _v(String id, String kind, [String? fig]) {
    final h = _items[id]?[kind];
    final v = h is Map ? h[fig ?? figure.value] : h;
    return v == null ? '' : '?v=$v';
  }

  String animPath(String id, [String? fig]) =>
      '$base/web/anim/${fig ?? figure.value}/${_src(id)}.webp${_v(id, 'a', fig)}';
  String posterPath(String id, [String? fig]) =>
      '$base/web/poster/${fig ?? figure.value}/${_src(id)}.webp${_v(id, 'p', fig)}';
  String picturePath(String id) => '$base/exercises/${_src(id)}.webp${_v(id, 'pic')}';
}
