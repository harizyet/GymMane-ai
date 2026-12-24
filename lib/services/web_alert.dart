import 'web_alert_stub.dart' if (dart.library.js_interop) 'web_alert_web.dart' as impl;

/// Browser-side rest alert. Browsers refuse sound that does not start from a tap, so the player is
/// unlocked on the first touch of the page and then reused when the rest ends.
void webAlertPrime() => impl.prime();

/// Plays the rest-over sound and buzzes where the browser allows it (Android Chrome; iOS has no vibration API).
void webAlertFire({required bool sound, required bool buzz}) => impl.fire(sound: sound, buzz: buzz);
