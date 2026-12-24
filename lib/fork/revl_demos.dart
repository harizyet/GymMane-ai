import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../theme/app_colors.dart';
import 'fork_strings.dart';
import 'media_fetch.dart';
import 'owngym.dart';
import 'owngym_player.dart';

/// Shared player for hosted REVL guides and bundled race illustrations.
class RevlDemos {
  RevlDemos._();
  static final RevlDemos instance = RevlDemos._();

  static const base = '${OwnGym.base}/revl';
  final ValueNotifier<int> revision = ValueNotifier(0);
  Map<String, Map<String, dynamic>> _items = const {};
  static const _raceBase = 'assets/race';
  Map<String, Map<String, dynamic>> _race = const {};
  Future<void>? _loading;

  @visibleForTesting
  void setManifestForTest(Map<String, dynamic> m) => _parse(m);

  @visibleForTesting
  void resetForTest() {
    _items = const {};
    _race = const {};
    _loading = null;
  }

  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    await Future.wait([_loadRace(), _loadHosted()]);
  }

  Future<void> _loadRace() async {
    try {
      final data = jsonDecode(await rootBundle.loadString('$_raceBase/manifest.json'));
      _race = {
        for (final e in data['exercises'] as List)
          e['id'] as String: e as Map<String, dynamic>,
      };
      revision.value++;
    } catch (error) {
      debugPrint('Race guides unavailable: $error');
    }
  }

  Future<void> _loadHosted() async {
    final bytes = await fetchCached('$base/manifest.json');
    if (bytes != null) {
      try {
        _parse(jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>);
      } catch (_) {}
    }
    revision.value++;
  }

  void _parse(Map<String, dynamic> m) {
    final items = m['items'];
    if (items is! Map) return;
    _items = {for (final e in items.entries) e.key as String: Map<String, dynamic>.from(e.value as Map)};
  }

  /// Follows the same on/off switch as the OwnGym demonstrations.
  bool has(String id) => OwnGym.instance.enabled && (_race.containsKey(id) || _items.containsKey(id));
  int get count => {..._items.keys, ..._race.keys}.length;

  List<String> framePaths(String id) => [
        if (_race.containsKey(id))
          for (final f in _race[id]!['frames'] as List) '$_raceBase/$f'
        else
          for (final f in (_items[id]?['f'] as List? ?? const [])) '$base/${f['p']}?v=${f['v']}',
      ];
  List<String> phases(String id) {
    final labels = _race[id]?['phases'] ?? _items[id]?['ph'];
    return labels is List ? labels.cast<String>() : const [];
  }
  String note(String id) => ((_race[id]?['note'] ?? _items[id]?['n']) as String?) ?? '';
}

final _frameCache = <String, DemoFrames>{};

Future<DemoFrames?> _loadSet(String id) async {
  final hit = _frameCache.remove(id);
  if (hit != null) {
    _frameCache[id] = hit;
    return hit;
  }
  final images = <ui.Image>[];
  for (final p in RevlDemos.instance.framePaths(id)) {
    final Uint8List? bytes;
    if (p.startsWith('assets/race/')) {
      try {
        bytes = Uint8List.sublistView(await rootBundle.load(p));
      } catch (_) {
        return null;
      }
    } else {
      bytes = await fetchCached(p);
    }
    if (bytes == null) return null;
    final f = await decodeFrames(bytes);
    if (f == null) return null;
    images.add(f.images.first);
  }
  if (images.isEmpty) return null;
  final frames = DemoFrames([for (final i in images) i], [for (final _ in images) const Duration(milliseconds: 1300)]);
  _frameCache[id] = frames;
  while (_frameCache.length > 12) {
    _frameCache.remove(_frameCache.keys.first);
  }
  return frames;
}

/// The illustrated phases of one REVL movement. `live` steps through them; otherwise the first is shown.
class RevlDemo extends StatefulWidget {
  const RevlDemo({
    super.key,
    required this.id,
    required this.height,
    required this.radius,
    required this.fallback,
    this.live = false,
    this.bordered = true,
    this.controls = false,
  });

  final String id;
  final double height;
  final double radius;
  final bool live;
  final bool bordered;
  final bool controls;
  final Widget Function() fallback;

  @override
  State<RevlDemo> createState() => _RevlDemoState();
}

class _RevlDemoState extends State<RevlDemo> {
  DemoPlayback? _pb;
  DemoFrames? _still;
  bool _failed = false;
  String? _loadedFor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RevlDemo old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id || old.live != widget.live) _load();
  }

  @override
  void dispose() {
    _pb?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final key = '${widget.id}|${widget.live}';
    if (_loadedFor == key) return;
    _loadedFor = key;
    final frames = await _loadSet(widget.id);
    if (!mounted || _loadedFor != key) return;
    if (frames == null) {
      setState(() => _failed = true);
      return;
    }
    _pb?.dispose();
    setState(() {
      _failed = false;
      if (widget.live) {
        _pb = DemoPlayback(frames, onChange: () => mounted ? setState(() {}) : null)
          ..speed = OwnGym.instance.defaultSpeed
          ..playing = OwnGym.instance.autoplay
          ..start();
        _still = null;
      } else {
        _pb = null;
        _still = frames;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return widget.fallback();
    final gc = context.gc;
    final idx = _pb?.index ?? 0;
    final img = _pb != null ? _pb!.frames.images[idx] : _still?.images.first;
    final phases = RevlDemos.instance.phases(widget.id);
    final phase = idx < phases.length ? phases[idx] : '';
    final frame = Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: gc.bgRaised2,
        borderRadius: BorderRadius.circular(widget.radius),
        border: widget.bordered ? Border.all(color: gc.border) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        label: 'Exercise illustration',
        image: true,
        child: Center(
          child: img == null ? const SizedBox.shrink() : RawImage(image: img, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
        ),
      ),
    );
    if (!widget.live || _pb == null) return frame;
    final note = RevlDemos.instance.note(widget.id);
    return Stack(children: [
      frame,
      Positioned(
        left: 10,
        top: 8,
        child: Text(ForkStrings.revlCredit,
            style: TextStyle(color: gc.textTertiary, fontSize: 10, shadows: const [Shadow(blurRadius: 3)])),
      ),
      if (phase.isNotEmpty)
        Positioned(
          right: 10,
          top: 8,
          child: Text('${idx + 1}/${phases.length} · $phase',
              style: TextStyle(color: gc.text, fontSize: 12, fontWeight: FontWeight.w700, shadows: const [Shadow(blurRadius: 3)])),
        ),
      if (widget.controls) Positioned(left: 8, bottom: 8, child: DemoControls(pb: _pb!, figureToggle: false)),
      if (widget.controls && note.isNotEmpty)
        Positioned(
          right: 10,
          bottom: 12,
          left: 190,
          child: Text(note, textAlign: TextAlign.right, style: TextStyle(color: gc.textSecondary, fontSize: 11, shadows: const [Shadow(blurRadius: 3)])),
        ),
    ]);
  }
}
