import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../theme/app_colors.dart';
import 'fork_strings.dart';
import 'media_fetch.dart';
import 'owngym.dart';

/// Decoded frames of one animation. Kept in a small LRU so revisiting an exercise does not decode again.
class DemoFrames {
  DemoFrames(this.images, this.durations);
  final List<ui.Image> images;
  final List<Duration> durations;
  int get length => images.length;
}

final _cache = <String, DemoFrames>{};
const _cacheLimit = 8;

Future<DemoFrames?> decodeFrames(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final images = <ui.Image>[];
    final durations = <Duration>[];
    for (var i = 0; i < codec.frameCount; i++) {
      final f = await codec.getNextFrame();
      images.add(f.image);
      durations.add(f.duration == Duration.zero ? const Duration(milliseconds: 80) : f.duration);
    }
    codec.dispose();
    return images.isEmpty ? null : DemoFrames(images, durations);
  } catch (_) {
    return null;
  }
}

Future<DemoFrames?> loadDemoFrames(String path) async {
  final hit = _cache.remove(path);
  if (hit != null) {
    _cache[path] = hit;
    return hit;
  }
  final bytes = await fetchCached(path);
  if (bytes == null) return null;
  final frames = await decodeFrames(bytes);
  if (frames == null) return null;
  _cache[path] = frames;
  while (_cache.length > _cacheLimit) {
    final oldest = _cache.keys.first;
    final gone = _cache.remove(oldest);
    // Images are not disposed here: a mounted player may still hold them. The GC releases them.
    gone?.images.length;
  }
  return frames;
}

/// Frame stepping, pause and speed over decoded frames. Pure logic so it can be tested without a widget.
class DemoPlayback {
  DemoPlayback(this.frames, {this.onChange});
  final DemoFrames frames;
  final VoidCallback? onChange;
  int index = 0;
  bool playing = true;
  double speed = 1;
  Timer? _timer;

  static const speeds = [0.25, 0.5, 1.0, 2.0];

  void start() {
    _timer?.cancel();
    if (!playing || frames.length < 2) return;
    final d = frames.durations[index];
    _timer = Timer(Duration(microseconds: (d.inMicroseconds / speed).round().clamp(10000, 4000000)), () {
      index = (index + 1) % frames.length;
      onChange?.call();
      start();
    });
  }

  void pause() {
    playing = false;
    _timer?.cancel();
    onChange?.call();
  }

  void play() {
    playing = true;
    start();
    onChange?.call();
  }

  void toggle() => playing ? pause() : play();

  void step(int delta) {
    playing = false;
    _timer?.cancel();
    index = (index + delta) % frames.length;
    if (index < 0) index += frames.length;
    onChange?.call();
  }

  void cycleSpeed() {
    final i = speeds.indexOf(speed);
    speed = speeds[(i + 1) % speeds.length];
    if (playing) start();
    onChange?.call();
  }

  void dispose() => _timer?.cancel();
}

/// A demonstration for one exercise. `live` plays the animation; otherwise the tiny poster is shown.
/// Any failure calls [fallback], which shows GymMane's own artwork.
class OwnGymDemo extends StatefulWidget {
  const OwnGymDemo({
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
  State<OwnGymDemo> createState() => _OwnGymDemoState();
}

class _OwnGymDemoState extends State<OwnGymDemo> {
  DemoPlayback? _pb;
  DemoFrames? _still;
  bool _failed = false;
  String? _loadedFor;

  @override
  void initState() {
    super.initState();
    OwnGym.instance.figure.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(OwnGymDemo old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id || old.live != widget.live) _load();
  }

  @override
  void dispose() {
    OwnGym.instance.figure.removeListener(_load);
    _pb?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final og = OwnGym.instance;
    final path = widget.live ? og.animPath(widget.id) : og.posterPath(widget.id);
    if (_loadedFor == path) return;
    _loadedFor = path;
    final frames = await loadDemoFrames(path);
    if (!mounted || _loadedFor != path) return;
    if (frames == null) {
      setState(() => _failed = true);
      return;
    }
    _pb?.dispose();
    setState(() {
      _failed = false;
      if (widget.live) {
        final og = OwnGym.instance;
        _pb = DemoPlayback(frames, onChange: () => mounted ? setState(() {}) : null)
          ..speed = og.defaultSpeed
          ..playing = og.autoplay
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
    final img = _pb != null ? _pb!.frames.images[_pb!.index] : _still?.images.first;
    final body = img == null
        ? const SizedBox.shrink()
        : RawImage(image: img, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    final frame = Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: gc.bgRaised2,
        borderRadius: BorderRadius.circular(widget.radius),
        border: widget.bordered ? Border.all(color: gc.border) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(label: 'Exercise demonstration', image: true, child: Center(child: body)),
    );
    if (!widget.controls || _pb == null) return frame;
    return Stack(children: [
      frame,
      Positioned(left: 8, bottom: 8, child: DemoControls(pb: _pb!)),
      Positioned(
        left: 10,
        top: 8,
        child: Text(ForkStrings.demoCredit,
            style: TextStyle(color: gc.textTertiary, fontSize: 10, shadows: const [Shadow(blurRadius: 3)])),
      ),
    ]);
  }
}

class DemoControls extends StatelessWidget {
  const DemoControls({super.key, required this.pb, this.figureToggle = true});
  final DemoPlayback pb;
  final bool figureToggle;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    Widget btn(IconData icon, String tip, VoidCallback onTap) => Semantics(
          button: true,
          label: tip,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 34,
              height: 34,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(color: gc.bgRaised2.withValues(alpha: 0.85), shape: BoxShape.circle),
              child: Icon(icon, size: 16, color: gc.text),
            ),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(pb.playing ? PhosphorIconsBold.pause : PhosphorIconsBold.play,
          pb.playing ? ForkStrings.demoPause : ForkStrings.demoPlay, pb.toggle),
      btn(PhosphorIconsBold.caretLeft, ForkStrings.demoPrev, () => pb.step(-1)),
      btn(PhosphorIconsBold.caretRight, ForkStrings.demoNext, () => pb.step(1)),
      Semantics(
        button: true,
        label: ForkStrings.demoSpeed,
        child: GestureDetector(
          onTap: pb.cycleSpeed,
          child: Container(
            height: 34,
            margin: const EdgeInsets.only(right: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: gc.bgRaised2.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(17)),
            child: Text('${pb.speed}×'.replaceAll('.0×', '×'), style: TextStyle(color: gc.text, fontSize: 12)),
          ),
        ),
      ),
      if (figureToggle)
        ValueListenableBuilder<String>(
        valueListenable: OwnGym.instance.figure,
        builder: (_, f, _) => Semantics(
          button: true,
          label: ForkStrings.demoFigure,
          child: GestureDetector(
            onTap: () => OwnGym.instance.setFigure(f == 'female' ? 'male' : 'female'),
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: gc.bgRaised2.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(17)),
              child: Text(f == 'female' ? '♀' : '♂', style: TextStyle(color: gc.text, fontSize: 14)),
            ),
          ),
        ),
      ),
    ]);
  }
}
