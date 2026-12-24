import '../models/exercise.dart';

/// Tags for finding exercises: some come with the exercise (type, kit, muscle, movement family, "revl"), the rest
/// are the owner's own, kept in the app data so they travel with backups. Search them with `#tag` or by typing
/// the tag as a word.
class ExerciseTags {
  ExerciseTags._();
  static final instance = ExerciseTags._();

  /// The owner's tags by exercise id. FitState owns the map and points this at it.
  Map<String, List<String>> user = {};

  static String clean(String raw) => raw
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'^#+'), '')
      .replaceAll(RegExp(r'[^a-z0-9à-ÿ]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  static List<String> parse(String raw) {
    final out = <String>[];
    for (final p in raw.split(RegExp(r'[,;\n]| #'))) {
      final t = clean(p);
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }
    return out;
  }

  // Tag the actual stations by stable ID, including shared catalogue entries.
  static const _sharedRaceIds = {'outdoor-run', 'skierg', 'rowing'};
  static const _hyrox = {
    ..._sharedRaceIds,
    'og-sled-push', 'hyrox-sled-pull', 'hyrox-burpee-broad-jump',
    'kettlebell-farmer-carry', 'hyrox-sandbag-lunge', 'revl-wall-ball',
  };
  static const _turfEngine = {
    ..._sharedRaceIds,
    'turf-sandbag-to-shoulder', 'revl-box-step-over', 'revl-box-jump-over',
    'turf-bikeerg', 'turf-oh-plate-lunge', 'turf-db-farmer-carry',
    'turf-line-facing-burpee', 'revl-alt-db-snatch', 'assault-bike',
  };

  static const _families = <String, String>{
    'dead-ball': r'dead ?ball',
    'burpee': r'burpee|devil',
    'hanging': r'toes to|knees to chest|hanging|kip swing|pull.?up',
    'olympic': r'clean|snatch|jerk|stoh|shoulder to overhead',
    'lunge': r'lunge|split squat',
    'squat': r'squat',
    'hinge': r'deadlift|rdl|swing|good morning|hip thrust',
    'press': r'press|jerk|stoh',
    'core': r'sit.?up|v.?up|plank|pike|hollow|crunch|toes to|knees to chest',
    'plyo': r'jump|burpee|box step|box jump',
    'carry': r'carry|farmer',
  };
  static final _familyRx = {for (final e in _families.entries) e.key: RegExp(e.value, caseSensitive: false)};

  final _builtInCache = <String, List<String>>{};

  /// Tags that come with the exercise itself.
  List<String> builtIn(Exercise e) => _builtInCache.putIfAbsent(e.id, () {
    final t = <String>{
      if (e.kind.isNotEmpty) clean(e.kind),
      if (e.equipment.isNotEmpty && e.equipment != 'Other') clean(e.equipment),
      if (e.primary.isNotEmpty) clean(e.primary),
      if (_hyrox.contains(e.id)) 'hyrox',
      if (_turfEngine.contains(e.id)) 'turf-engine',
      if (e.id.startsWith('revl-')) ...['revl', 'class'],
    };
    final hay = '${e.name} ${e.aliases.join(' ')}';
    for (final f in _familyRx.entries) {
      if (f.value.hasMatch(hay)) t.add(f.key);
    }
    t.remove('');
    return t.toList();
  });

  List<String> userTags(String id) => user[id] ?? const [];

  List<String> all(Exercise e) => [
    ...userTags(e.id),
    ...builtIn(e).where((b) => !userTags(e.id).contains(b)),
  ];

  /// Every tag in use (own and built in) for the given exercises, most used first.
  List<String> popular(Iterable<Exercise> list, {int max = 14}) {
    final n = <String, int>{};
    for (final e in list) {
      for (final t in all(e)) {
        n[t] = (n[t] ?? 0) + 1;
      }
    }
    final keys = n.keys.toList()..sort((a, b) => n[b] != n[a] ? n[b]!.compareTo(n[a]!) : a.compareTo(b));
    return keys.take(max).toList();
  }

  /// `#tag` finds exercises whose tag starts with it (every `#` word must match). A plain word also finds
  /// the owner's own tags and the exact built-in ones, so "revl" or "dead-ball" work without the `#`.
  bool matches(Exercise e, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final tags = all(e);
    if (q.startsWith('#')) {
      final wanted = [for (final w in q.split(RegExp(r'\s+'))) clean(w)].where((w) => w.isNotEmpty);
      if (wanted.isEmpty) return true;
      return wanted.every((w) => tags.any((t) => t == w || t.startsWith(w)));
    }
    final w = clean(q);
    if (w.length < 2) return false;
    return userTags(e.id).any((t) => t.startsWith(w) || t.contains(w)) || builtIn(e).contains(w);
  }
}
