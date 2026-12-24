import 'safe_area_stub.dart' if (dart.library.js_interop) 'safe_area_web.dart' as impl;

/// The bottom safe-area inset (iPhone home indicator) in logical pixels. Flutter on the web reports no
/// safe-area padding, so a bar placed at the bottom edge sat in the strip where iOS swallows touches
/// and only its top part reacted. 0 where the browser has no such inset.
double webSafeBottom() => impl.webSafeBottom();
