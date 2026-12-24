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

  static String get aiCreate => _es ? 'Crear con IA' : 'Create with AI';
  static String get aiSuggestion => _es ? 'Sugerencia de IA' : 'AI Suggestion';
  static String get aiSuggestionHint => _es ? 'Un entrenamiento para hoy con tu equipo' : 'A workout for today with your equipment';
  static String get aiStart => _es ? 'Empezar entrenamiento' : 'Start workout';
  static String get aiSuggestionGroup => _es ? 'Sugerencias de IA' : 'AI suggestions';
  static String get aiSuggestionSaved => _es ? 'Se guarda en la carpeta «Sugerencias de IA» para repetirlo.' : 'Saved in the "AI suggestions" folder so you can repeat it.';
  static String get aiWhereAmI => _es ? 'Dónde estás' : 'Where are you?';
  static String get aiBodyweightOnly => _es ? 'Sin equipo' : 'No equipment';
  static String get aiFullGym => _es ? 'Gimnasio completo' : 'Full gym';
  static String get aiEquipment => _es ? 'Equipo disponible' : 'Equipment you have';
  static String get aiMinutes => _es ? 'Minutos por sesión' : 'Minutes per session';
  static String get aiSessions => _es ? 'Sesiones' : 'Sessions';
  static String get aiNoAnchors => _es ? 'Sin anclajes' : 'No anchors';
  static String get aiNoOverhead => _es ? 'Sin trabajo por encima de la cabeza' : 'No overhead work';
  static String aiPlace(String? name) => name == null
      ? (_es ? 'Sin lugar activo: solo peso corporal' : 'No active place: bodyweight only')
      : (_es ? 'Equipo de $name' : 'Equipment from $name');
  static String get aiGenerate => _es ? 'Generar borrador' : 'Generate draft';
  static String get aiWorking => _es ? 'Generando… puede tardar un minuto' : 'Generating… this can take a minute';
  static String get aiReview => _es ? 'Revisar e importar' : 'Review and import';
  static String get aiUnavailable => _es
      ? 'El planificador no está disponible. Tus entrenos manuales no cambian.'
      : "The planner isn't available. Your manual workflow is unchanged.";
  static String get aiBusy => _es ? 'El modelo está ocupado. Inténtalo de nuevo en un momento.' : 'The model is busy. Try again in a moment.';
  static String get aiInvalid => _es
      ? 'No salió un borrador válido. No se guardó nada. Prueba otra vez o cambia las restricciones.'
      : 'No valid draft came back. Nothing was saved. Try again or change the constraints.';
  static String get aiNoCandidates => _es
      ? 'Ningún ejercicio cumple estos límites con tu equipo.'
      : 'No exercise passes these limits with your equipment.';
  static String get aiSource => _es ? 'Borrador de IA. Revísalo antes de importar.' : 'AI draft. Review it before importing.';
  static String aiEstimate(int minutes) => _es ? '≈ $minutes min' : '≈ $minutes min';
  static String aiLosses(String list) => _es ? 'Se perdería: $list' : 'Would be lost: $list';

  static String get demoPlay => _es ? 'Reproducir' : 'Play';
  static String get demoPause => _es ? 'Pausar' : 'Pause';
  static String get demoPrev => _es ? 'Fotograma anterior' : 'Previous frame';
  static String get demoNext => _es ? 'Fotograma siguiente' : 'Next frame';
  static String get demoSpeed => _es ? 'Velocidad' : 'Playback speed';
  static String get demoFigure => _es ? 'Cambiar modelo' : 'Switch figure';
  static String get demoCredit => 'OwnGym exercise library · CC BY 4.0';

  static String get demoSettings => _es ? 'Demostraciones de ejercicios' : 'Exercise demonstrations';
  static String get demoSettingsHint => _es
      ? 'Animaciones renderizadas de OwnGym. Si están desactivadas se usan los dibujos de GymMane.'
      : "Rendered animations from OwnGym. When off, GymMane's own drawings are used.";
  static String get demoFigureSetting => _es ? 'Modelo por defecto' : 'Default figure';
  static String get demoFemale => _es ? 'Femenino' : 'Female';
  static String get demoMale => _es ? 'Masculino' : 'Male';
  static String get demoAutoplay => _es ? 'Reproducir automáticamente' : 'Play automatically';
  static String get demoSpeedSetting => _es ? 'Velocidad por defecto' : 'Default speed';
}
