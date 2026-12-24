import 'dart:js_interop';

import 'package:web/web.dart' as web;

web.HTMLAudioElement? _audio;
var _unlocked = false;
var _armed = false;

web.HTMLAudioElement _element() {
  var a = _audio;
  if (a == null) {
    final url = Uri.parse(web.document.baseURI).resolve('assets/assets/audio/rest_over.wav').toString();
    a = web.HTMLAudioElement()
      ..src = url
      ..preload = 'auto';
    _audio = a;
  }
  return a;
}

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
      final a = _element();
      a.muted = true;
      a.play().toDart.then((_) {
        a.pause();
        a.currentTime = 0;
        a.muted = false;
      }, onError: (Object _) {
        a.muted = false;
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
    a.muted = false;
    a.currentTime = 0;
    a.play().toDart.catchError((Object _) => null);
  } catch (_) {}
}
