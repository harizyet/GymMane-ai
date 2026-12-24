import '../services/plan_share.dart';
import 'owngym.dart';
import 'revl_catalogue.dart';

/// A scanned class programme as the planner returns it, editable during review. The original text is never
/// altered; edits live on these objects and become the routine the owner starts or logs.
class ScanItem {
  ScanItem({
    required this.raw,
    required this.name,
    required this.nameRaw,
    this.amount,
    this.unit = 'other',
    this.note = '',
    this.flags = const [],
    this.levels,
    this.scheme,
    this.matchStatus = 'new',
    this.candidates = const [],
    List<ScanItem>? alternatives,
    this.parts = const [],
    this.mult,
    this.hasUnconfirmed = false,
  }) : alternatives = alternatives ?? [] {
    // A new exercise keeps the gym's own wording until its abbreviations are confirmed.
    if ((matchStatus == 'new' || matchStatus == 'maybe') && hasUnconfirmed && nameRaw.isNotEmpty) name = nameRaw;
    final top = candidates.isEmpty ? null : candidates.first;
    if (matchStatus == 'exact' || matchStatus == 'likely') chosenId = top?.id;
  }

  final String raw;
  String name;
  final String nameRaw;
  String? amount;
  String unit;
  String note;
  final List<String> flags;
  /// Slash amounts. Three values (40/30/20) are the gym's white/grey/black levels, ordered by size (white is
  /// the easiest). Two values (200/150 m) are not levels: they are an option the owner picks per line.
  final List<int>? levels;

  /// Reps for each round of a movement under a scheme line such as "10-8-6-4".
  final List<int>? scheme;
  String level = 'white';
  final Map<int, String> setLevels = {}; // set (round) index -> the level actually done on that set
  String? levelPick; // the level actually done on this line, when it differs from the programme's
  int pick = 0; // which of a two-value option is chosen, in the order written
  final String matchStatus; // exact, likely, maybe, new
  final List<({String id, String name, double score})> candidates;
  final List<ScanItem> alternatives;

  /// The hanging core family (toes to bar / toes to hips / knees to chest). The floor option is usually V-Up.
  bool get isHangingCore => RegExp(r'toes to (bar|hips)|knees to chest|\b(ttb|tth|k2c)\b', caseSensitive: false).hasMatch(name);
  bool get hasVUp => alternatives.any((a) => RegExp(r'v-?up', caseSensitive: false).hasMatch(a.name));
  final List<ScanItem> parts;
  final String? mult;
  final bool hasUnconfirmed;
  bool get hasLevels => levels?.length == 3;
  bool get hasOptions => levels?.length == 2;
  /// Details for an exercise that is not in the library yet. Null means guess from the name.
  String? muscle;
  String? equipment;
  String? mode; // reps, time or cardio
  String? chosenId; // a catalogue exercise the owner (or an exact match) settled on
  bool removed = false;

  bool get isText => flags.contains('text');
  bool get ambiguous => flags.contains('ambiguous_amount');
  bool get needsCheck => !removed && !isText && chosenId == null && matchStatus == 'maybe';
  bool get isNew => !isText && chosenId == null && matchStatus != 'maybe';

  /// "F = 25/20/15 M = 30/25/20" gives the owner's own row (the demo figure setting says which); otherwise the
  /// levels as written.
  static List<int>? _levelsOf(Map<String, dynamic> j) {
    final by = j['levels_by_sex'];
    final key = OwnGym.instance.figure.value == 'male' ? 'M' : 'F';
    final raw = (by is Map && by[key] is List) ? by[key] as List : j['levels'] as List?;
    return raw == null ? null : [for (final n in raw) (n as num).toInt()];
  }

  factory ScanItem.fromJson(Map<String, dynamic> j) {
    final uncertain = (j['expanded'] as List? ?? const []).isNotEmpty;
    final m = revlScanMatch(j['name'] as String? ?? '', uncertain: uncertain) ??
        (j['match'] as Map?) ?? const {};
    return ScanItem(
      raw: j['raw'] as String? ?? '',
      name: j['name'] as String? ?? '',
      nameRaw: j['name_raw'] as String? ?? (j['name'] as String? ?? ''),
      amount: (j['levels_by_sex'] is Map && _levelsOf(j) != null) ? _levelsOf(j)!.join('/') : j['amount'] as String?,
      unit: j['unit'] as String? ?? 'other',
      note: j['note'] as String? ?? '',
      flags: [for (final f in (j['flags'] as List? ?? const [])) '$f'],
      levels: _levelsOf(j),
      scheme: j['scheme'] == null ? null : [for (final n in j['scheme'] as List) (n as num).toInt()],
      matchStatus: m['status'] as String? ?? 'new',
      candidates: [
        for (final c in (m['candidates'] as List? ?? const []))
          (id: c['id'] as String, name: c['name'] as String, score: (c['score'] as num).toDouble()),
      ],
      alternatives: [for (final a in (j['alternatives'] as List? ?? const [])) ScanItem.fromJson(a as Map<String, dynamic>)],
      parts: [for (final a in (j['parts'] as List? ?? const [])) ScanItem.fromJson(a as Map<String, dynamic>)],
      mult: j['mult'] as String?,
      hasUnconfirmed: uncertain,
    );
  }

  /// The amount for the chosen level ("30" from 40/30/20 at grey); the amount as written otherwise.
  String? get chosenAmount => amountAt(null);

  /// The level done on a set: its own choice, else the line's, else the programme's.
  String levelOfSet(int i) => setLevels[i] ?? levelPick ?? level;

  /// The amount for a set (or the line when [set] is null).
  String? amountAt(int? set) {
    final l = levels;
    if (l == null || amount == null || amount!.split('/').length != l.length) return amount;
    if (l.length == 2) return '${l[pick.clamp(0, 1)]}';
    final up = [...l]..sort();
    return '${up[const {'white': 0, 'grey': 1, 'black': 2}[set == null ? (levelPick ?? level) : levelOfSet(set)]!]}';
  }

  /// The three values by level, e.g. white 20 / grey 30 / black 40.
  String levelAmount(String l) {
    final up = [...levels!]..sort();
    return _format('${up[const {'white': 0, 'grey': 1, 'black': 2}[l]!]}');
  }

  /// The prescription for one of the two options, e.g. "200 m".
  String optionLabel(int i) => _format('${levels![i]}');

  /// The prescription at the chosen level, e.g. "30 cal".
  String get prescription => scheme != null ? '${scheme!.join('-')} reps' : (chosenAmount == null ? '' : _format(chosenAmount!));

  String _format(String a) {
    return switch (unit) {
      'cal' => a == 'max' ? 'max calories' : '$a cal',
      'm' || 'km' => '$a $unit',
      'sec' => a.startsWith(':') ? '${a.substring(1)} s' : a,
      'min' => '$a min',
      'reps' => '$a${mult == null || mult == '1' ? '' : ' (×$mult)'} reps',
      _ => a,
    };
  }
}

class ScanSection {
  ScanSection({
    required this.label,
    required this.kind,
    required this.items,
    this.capMin,
    this.rounds,
    this.note = '',
    this.flow = const [],
    this.teamSize,
  });

  final String label;
  final String kind;
  final double? capMin;
  final int? rounds;
  final String note;
  final List<List<int>> flow;
  final int? teamSize;
  final List<ScanItem> items;

  factory ScanSection.fromJson(Map<String, dynamic> j) => ScanSection(
        label: j['label'] as String? ?? '',
        kind: j['kind'] as String? ?? 'other',
        capMin: (j['cap_min'] as num?)?.toDouble(),
        rounds: (j['rounds'] as num?)?.toInt(),
        note: j['note'] as String? ?? '',
        teamSize: (j['team_size'] as num?)?.toInt(),
        flow: [
          for (final r in (j['flow'] as List? ?? const [])) [for (final n in r as List) (n as num).toInt()],
        ],
        items: [for (final i in (j['items'] as List? ?? const [])) ScanItem.fromJson(i as Map<String, dynamic>)],
      );

  /// "A · 3 rounds · cap 9 min · In pairs 1:1"
  String get heading {
    String m(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';
    final bits = [
      label,
      if (kind == 'amrap') 'AMRAP',
      if (kind == 'emom') 'EMOM',
      if (kind == 'ladder') 'ladder',
      if (rounds != null) '$rounds rounds',
      if (teamSize != null) 'teams of $teamSize',
      if (capMin != null) 'cap ${m(capMin!)} min',
      if (flow.isNotEmpty) 'ladder flow ${flow.length} rounds',
      if (note.isNotEmpty) note,
    ];
    return bits.join(' · ');
  }
}

class ScanProgramme {
  ScanProgramme({required this.title, required this.sections, this.notes = const [], this.unparsed = const [], this.terms = const []});

  String title;
  String _level = 'white';
  String get level => _level;
  set level(String v) {
    _level = v;
    void walk(ScanItem i) {
      i.level = v;
      i.alternatives.forEach(walk);
      i.parts.forEach(walk);
    }

    for (final s in sections) {
      s.items.forEach(walk);
    }
  }

  bool get hasLevels {
    bool any(ScanItem i) => i.hasLevels || i.alternatives.any(any) || i.parts.any(any);
    return sections.any((s) => s.items.any((i) => !i.removed && any(i)));
  }

  final List<ScanSection> sections;
  final List<String> notes;
  final List<String> unparsed;
  final List<({String abbr, String meaning})> terms; // expansions still waiting for the owner's confirmation

  factory ScanProgramme.fromJson(Map<String, dynamic> j) => ScanProgramme(
        title: j['title'] as String? ?? '',
        sections: [for (final s in (j['sections'] as List? ?? const [])) ScanSection.fromJson(s as Map<String, dynamic>)],
        notes: [for (final n in (j['notes'] as List? ?? const [])) '$n'],
        unparsed: [for (final n in (j['unparsed'] as List? ?? const [])) '$n'],
        terms: [
          for (final t in (j['unconfirmed_terms'] as List? ?? const [])) (abbr: t['abbr'] as String, meaning: t['meaning'] as String),
        ],
      );

  int get itemCount => sections.fold(0, (n, s) => n + s.items.where((i) => !i.removed && !i.isText).length);
  int get newCount => sections.fold(0, (n, s) => n + s.items.where((i) => !i.removed && i.isNew).length);
  int get toCheck => sections.fold(0, (n, s) => n + s.items.where((i) => i.needsCheck).length);

  /// One routine holding the whole programme in order, exactly as written. Class workouts are run by the
  /// coach, so every set has rest 0 (no rest timers). The prescription of each line stays in its note, so
  /// the original programme is intact whatever the owner later substitutes or scales.
  PlanRoutine toPlan({required String name, String group = ''}) {
    final out = <PlanItem>[];
    var firstNote = notes.isEmpty ? '' : notes.join('\n');
    for (final s in sections) {
      var first = true;
      for (final it in s.items) {
        if (it.removed || it.isText) continue;
        final lines = <String>[
          if (first) s.heading,
          if (it.raw.isNotEmpty) 'Board: ${it.raw}',
          if (s.kind == 'ladder' || s.flow.isNotEmpty) 'Ladder: ${s.flow.map((r) => r.join('-')).join(' | ')}',
          if (it.hasLevels && it.setLevels.isNotEmpty && (s.kind == 'rounds' ? (s.rounds ?? 1) : 1) > 1)
            'Prescribed by set: ${[for (var r = 0; r < (s.rounds ?? 1); r++) '${r + 1}) ${_cap(it.levelOfSet(r))} ${it.amountAt(r)}'].join(' · ')} ${it.unit} (written ${it.amount})'
          else if (it.prescription.isNotEmpty) 'Prescribed: ${it.prescription}${it.hasLevels ? ' (${_cap(it.levelPick ?? level)}; written ${it.amount})' : it.hasOptions ? ' (chosen from ${it.amount})' : ''}',
          if (it.ambiguous) 'Check amount: ${it.amount} (each side?)',
          if (it.note.isNotEmpty) it.note,
          if (it.alternatives.isNotEmpty) 'Or: ${it.alternatives.map((a) => a.raw).join(' / ')}',
          if (firstNote.isNotEmpty && out.isEmpty) 'Programme notes: $firstNote',
        ];
        first = false;
        out.add(_planItem(it, s, lines.join('\n')));
      }
    }
    return PlanRoutine(name, out, group: group);
  }

  PlanItem _planItem(ScanItem it, ScanSection s, String note) {
    final rounds = s.rounds ?? 1;
    final n = it.chosenAmount;
    final isCal = it.unit == 'cal';
    final isDist = it.unit == 'm' || it.unit == 'km';
    final isTime = it.unit == 'sec' || it.unit == 'min';
    int? first(String? a) => a == null ? null : int.tryParse(RegExp(r'\d+').firstMatch(a)?.group(0) ?? '');
    PlanSet one(int? v) {
      if (isDist) return PlanSet(km: v == null ? null : (it.unit == 'km' ? v.toDouble() : v / 1000), restSec: 0);
      if (isTime) {
        final secs = _seconds(n);
        return PlanSet(sec: secs, restSec: 0);
      }
      if (isCal) return PlanSet(cal: v, restSec: 0);
      return PlanSet(reps: v, restSec: 0);
    }

    final sets = <PlanSet>[];
    if (it.scheme != null) {
      for (final v in it.scheme!) {
        sets.add(one(v));
      }
    } else if (n == null || n == 'max') {
      sets.add(one(null));
    } else {
      for (var r = 0; r < (s.kind == 'rounds' ? rounds : 1); r++) {
        sets.add(one(first(it.hasLevels ? it.amountAt(r) : n)));
      }
    }
    final cardio = isCal || isDist;
    final lower = it.name.toLowerCase();
    final guessed = cardio || RegExp(r'squat|lunge|jump|run|burpee|box|bike|erg|ski|row|wall ball|thruster').hasMatch(lower)
        ? 'quads'
        : RegExp(r'press|clean|snatch|overhead|push').hasMatch(lower)
            ? 'shoulders'
            : RegExp(r'pull|row|deadlift|swing').hasMatch(lower)
                ? 'back'
                : RegExp(r'hollow|v-up|sit|crunch|plank|toes|knees|bar').hasMatch(lower)
                    ? 'abdomen'
                    : 'quads';
    final muscle = it.muscle ?? guessed;
    final modeNow = it.mode == null ? (cardio ? 'cardio' : (isTime ? 'time' : '')) : (it.mode == 'reps' ? '' : it.mode!);
    return PlanItem(
      it.name,
      sets.length,
      id: it.chosenId,
      exactNameOnly: it.chosenId == null,
      plan: sets,
      loggingNote: note,
      muscle: muscle,
      equipment: it.equipment ?? _equipment(lower),
      mode: modeNow,
      ladder: [for (final a in it.alternatives) a.name],
    );
  }

  static String _cap(String v) => v.isEmpty ? v : v[0].toUpperCase() + v.substring(1);

  static int? _seconds(String? a) {
    if (a == null) return null;
    final m = RegExp(r'^:?(\d+)(?::(\d\d))?').firstMatch(a.trim());
    if (m == null) return null;
    if (a.trim().startsWith(':')) return int.parse(m.group(1)!);
    return m.group(2) == null ? int.parse(m.group(1)!) * 60 : int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }

  static String _equipment(String n) {
    if (RegExp(r'dumbbell|\bdb\b').hasMatch(n)) return 'Dumbbell';
    if (RegExp(r'kettlebell|\bkb\b').hasMatch(n)) return 'Kettlebell';
    if (n.contains('barbell')) return 'Barbell';
    if (RegExp(r'erg|bike|run|row').hasMatch(n)) return 'Machine';
    return 'Bodyweight';
  }
}
