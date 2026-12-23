import 'package:intl/intl.dart';

/// Texts for features added in this fork. They live outside the translation files so upstream's generated
/// localisation code stays untouched and merges cleanly. English, with Spanish as the upstream author's language;
/// every other language shows English until a translation is added upstream-style.
class ForkStrings {
  ForkStrings._();

  static bool get _es => Intl.getCurrentLocale().toLowerCase().startsWith('es');

  static String syncRescued(int n) => _es
      ? (n == 1
          ? 'Se conservó 1 entreno de este dispositivo tras un conflicto de sincronización'
          : 'Se conservaron $n entrenos de este dispositivo tras un conflicto de sincronización')
      : (n == 1
          ? 'Kept 1 workout from this device after a sync conflict'
          : 'Kept $n workouts from this device after a sync conflict');

  static String get recoveryTitle => _es ? 'Copias de recuperación' : 'Recovery copies';

  static String get recoveryHow => _es
      ? 'Dos dispositivos guardaron a la vez. Este dispositivo conservó lo que tenía antes de tomar la versión del servidor. Los entrenos se recuperaron solos; descarga una copia si necesitas algo más.'
      : "Two devices saved at once. This device kept what it had before taking the server's version. Workouts were put back automatically; download a copy if you need anything else.";

  static String recoveryDownload(String when) => _es ? 'Descargar copia de $when' : 'Download copy from $when';
}
