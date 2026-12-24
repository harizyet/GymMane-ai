import 'dart:js_interop';

import 'package:web/web.dart' as web;

web.HTMLAudioElement? _audio;
var _unlocked = false;
var _armed = false;

String _asset(String name) => Uri.parse(web.document.baseURI).resolve('assets/assets/audio/$name').toString();

web.HTMLAudioElement _element() => _audio ??= web.HTMLAudioElement()..preload = 'auto';

void prime() {
  if (_armed) return;
  _armed = true;
  late final JSFunction handler;
  handler = (web.Event _) {
    if (_unlocked) return;
    _unlocked = true;
    for (final type in const ['pointerdown', 'touchend', 'click', 'keydown']) {
      web.document.removeEventListener(type, handler);
    }
    try {
      // Unlock with the silent clip, never the real sound, so nothing audible happens on the first tap.
      final a = _element();
      a.src = _asset('silence.wav');
      a.volume = 0;
      a.play().toDart.then((_) {
        a.pause();
        a.currentTime = 0;
        a.volume = 1;
      }, onError: (Object _) {
        a.volume = 1;
        _unlocked = false;
      });
    } catch (_) {
      _unlocked = false;
    }
  }.toJS;
  for (final type in const ['pointerdown', 'touchend', 'click', 'keydown']) {
    web.document.addEventListener(type, handler);
  }
}

void fire({required bool sound, required bool buzz}) {
  if (buzz) {
    try {
      web.window.navigator.vibrate([350.toJS, 180.toJS, 350.toJS, 180.toJS, 600.toJS].toJS);
    } catch (_) {}
  }
  if (!sound) return;
  try {
    final a = _element();
    a.pause();
    a.src = _asset('rest_over.wav');
    a.volume = 1;
    a.currentTime = 0;
    a.play().toDart.catchError((Object _) => null);
  } catch (_) {}
}
