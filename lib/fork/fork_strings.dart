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
  static String get scanTitle => _es ? 'Escanear entrenamiento' : 'Scan Workout';
  static String get scanHint => _es ? 'Fotografía el programa de la clase' : 'Photograph the class programme';
  static String get scanPhoto => _es ? 'Hacer o elegir una foto' : 'Take or choose a photo';
  static String get scanPaste => _es ? 'Pegar texto' : 'Paste text instead';
  static String get scanRead => _es ? 'Leer texto' : 'Read text';
  static String get scanReading => _es ? 'Leyendo la pantalla… puede tardar un minuto' : 'Reading the screen… this can take a minute';
  static String get scanBusy => _es ? 'El modelo está ocupado. Inténtalo de nuevo en un momento.' : 'The model is busy. Try again in a moment.';
  static String get scanOffline => _es ? 'Sin conexión con el servidor. Puedes pegar el texto del programa.' : 'No connection to the server. You can paste the programme text instead.';
  static String get scanUnreadable => _es ? 'No se pudo leer un programa en esa imagen. Prueba con otra foto o pega el texto.' : "Couldn't read a programme from that image. Try another photo or paste the text.";
  static String get scanUnavailable => _es ? 'El lector de programas no está disponible ahora.' : 'The programme reader is not available right now.';
  static String get scanName => _es ? 'Nombre' : 'Name';
  static String get scanTerms => _es ? 'Abreviaturas por confirmar' : 'Abbreviations to confirm';
  static String get scanLevel => _es ? 'Nivel' : 'Level';
  static String get revlCredit => _es ? 'Ilustración IA · en revisión' : 'AI illustration · for review';
  static String get tagsTitle => _es ? 'Etiquetas' : 'Tags';
  static String get tagAdd => _es ? '+ etiqueta' : '+ tag';
  static String get tagAddTitle => _es ? 'Añadir etiquetas' : 'Add tags';
  static String get tagAddHint => _es ? 'Separadas por comas' : 'Separated by commas';
  static String get tagSearchHint => _es ? 'Busca con #etiqueta' : 'Search with #tag';
  static String get calTitle => _es ? 'Calorías' : 'Calories';
  static String get calCol => 'CAL';
  static String scanLevelName(String l) => _es ? const {'white': 'Blanco', 'grey': 'Gris', 'black': 'Negro'}[l]! : const {'white': 'White', 'grey': 'Grey', 'black': 'Black'}[l]!;
  static String get scanLevelHint => _es ? 'Los números 40/30/20 son por nivel; toca un ejercicio para el nivel que hiciste.' : 'Numbers like 40/30/20 are per level. Tap a level on an exercise for the one you actually did.';
  static String get scanConfirm => _es ? 'Confirmar' : 'Confirm';
  static String get scanCheck => _es ? 'Revisar' : 'Check';
  static String get scanNew => _es ? 'Nuevo' : 'New';
  static String get scanMatched => _es ? 'En tu biblioteca' : 'In your library';
  static String scanToCheck(int n) => _es ? '$n por revisar' : '$n to check';
  static String get scanUnparsed => _es ? 'Líneas que no se entendieron (se conservan como notas)' : "Lines I couldn't understand (kept as notes)";
  static String get scanStart => _es ? 'Empezar entrenamiento' : 'Start workout';
  static String get scanLogAfter => _es ? 'Registrar después del entreno' : 'Log after training';
  static String get scanLog => _es ? 'Registrar entrenamiento' : 'Log workout';
  static String get scanSave => _es ? 'Guardar para después' : 'Save for later';
  static String get scanSaved => _es ? 'Guardado en «Programas de clase»' : 'Saved in "Class programmes"';
  static String get scanGroup => _es ? 'Programas de clase' : 'Class programmes';
  static String get scanTranscript => _es ? 'Texto leído (editable)' : 'Text as read (editable)';
  static String get scanReread => _es ? 'Volver a leer' : 'Read again';
  static String get scanEdit => _es ? 'Editar línea' : 'Edit line';
  static String get scanAmount => _es ? 'Cantidad' : 'Amount';
  static String scanNewCount(int n) => _es ? '$n ejercicios nuevos se añadirán a tu biblioteca' : '$n new exercise${n == 1 ? '' : 's'} will be added to your library';
  static String get scanAddVUp => _es ? '+ V-Up como opción' : '+ V-Up as an option';
  static String get scanFind => _es ? 'Buscar en la biblioteca' : 'Find in library';
  static String get scanMuscle => _es ? 'Músculo' : 'Muscle';
  static String get scanGear => _es ? 'Equipo' : 'Equipment';
  static String get scanType => _es ? 'Tipo' : 'Type';
  static String scanTypeName(String m) => _es ? const {'reps': 'Repeticiones', 'time': 'Tiempo', 'cardio': 'Cardio'}[m]! : const {'reps': 'Reps', 'time': 'Timed', 'cardio': 'Cardio'}[m]!;
  static String get scanRemove => _es ? 'Quitar' : 'Remove';
  static String get scanDone => _es ? 'Listo' : 'Done';
  static String get scanEachSide => _es ? '¿Por lado?' : 'Each side?';
  static String get scanClassNote => _es ? 'Sin temporizadores de descanso: el entrenador marca el ritmo.' : 'No rest timers: the coach runs the clock.';
  static String get aiMinutes => _es ? 'Minutos por sesión' : 'Minutes per session';
  static String get aiSessions => _es ? 'Sesiones' : 'Sessions';
  static String get aiNoAnchors => _es ? 'Sin anclajes' : 'No anchors';
  static String get aiNoOverhead => _es ? 'Sin trabajo por encima de la cabeza' : 'No overhead work';
  static String aiPlace(String? name) => name == null
      ? (_es ? 'Sin lugar activo: solo peso corporal' : 'No active place: bodyweight only')
      : (_es ? 'Equipo de $name' : 'Equipment from $name');
  static String get aiGoalLabel => _es ? 'Tu objetivo (opcional)' : 'Your goal (optional)';
  static String get aiGoalHint => _es ? 'p. ej. Me preparo para HYROX dentro de 12 semanas' : 'e.g. I\'m training for HYROX in 12 weeks';
  static String get aiGoalNote => _es ? 'Se guarda en este dispositivo y solo lo lee el modelo de tu red.' : 'Saved on this device and only read by the model on your network.';
  static String aiWeeksOut(int w) => _es ? 'faltan $w semanas' : '$w weeks out';
  static String aiBuiltFor(String s) => _es ? 'Hecho para: $s' : 'Built for: $s';
  static String get aiAdjusted => _es ? 'Ajustado' : 'Adjusted';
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
