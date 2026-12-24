import 'workout.dart';

/// The target of one planned set, frozen when the session starts.
/// Unlike [SessionSet.reps] and [SessionSet.weight] it never changes while the user logs the real result.
class SetTarget {
  const SetTarget({this.reps, this.repsMax, this.weightKg, this.sec, this.km, this.cal, this.kind = SetKind.normal, this.restSec, this.gear});
  final int? reps;
  final int? repsMax;
  final double? weightKg;
  final int? sec;
  final double? km;
  final int? cal;
  final SetKind kind;

  /// Planned rest after this set, when the plan gave one for this set alone.
  final int? restSec;

  /// Planned equipment label, kept as written.
  final String? gear;

  bool get isEmpty => reps == null && weightKg == null && sec == null && km == null && cal == null && gear == null && restSec == null;

  Map<String, dynamic> toJson() => {
        if (reps != null) 'r': reps,
        if (repsMax != null) 'rm': repsMax,
        if (weightKg != null) 'w': weightKg,
        if (sec != null) 't': sec,
        if (km != null) 'km': km,
        if (cal != null) 'cl': cal,
        if (kind != SetKind.normal) 'k': kind.index,
        if (restSec != null) 'rs': restSec,
        if (gear != null) 'ge': gear,
      };

  factory SetTarget.fromJson(Map<String, dynamic> j) => SetTarget(
        reps: (j['r'] as num?)?.toInt(),
        repsMax: (j['rm'] as num?)?.toInt(),
        weightKg: (j['w'] as num?)?.toDouble(),
        sec: (j['t'] as num?)?.toInt(),
        km: (j['km'] as num?)?.toDouble(),
        cal: (j['cl'] as num?)?.toInt(),
        kind: setKindFrom(j['k']),
        restSec: (j['rs'] as num?)?.toInt(),
        gear: j['ge'] as String?,
      );
}

enum SetStatus { done, skipped, extra }

/// What happened to one set slot of a planned exercise.
class SetRecord {
  const SetRecord(this.index, this.status, {this.target, this.logged, this.gear});

  /// Position of the set in the session (0-based, warm-ups included).
  final int index;
  final SetStatus status;

  /// Frozen plan for this set. Null for sets added during the session.
  final SetTarget? target;

  /// Position in [LoggedExercise.sets] for a done set.
  final int? logged;

  /// Equipment label actually used, when it was recorded.
  final String? gear;

  Map<String, dynamic> toJson() => {
        'i': index,
        's': status.name,
        if (target != null) 'tg': target!.toJson(),
        if (logged != null) 'l': logged,
        if (gear != null) 'ge': gear,
      };

  factory SetRecord.fromJson(Map<String, dynamic> j) => SetRecord(
        (j['i'] as num).toInt(),
        SetStatus.values.firstWhere((s) => s.name == j['s'], orElse: () => SetStatus.done),
        target: j['tg'] is Map ? SetTarget.fromJson((j['tg'] as Map).cast<String, dynamic>()) : null,
        logged: (j['l'] as num?)?.toInt(),
        gear: j['ge'] as String?,
      );
}

/// Planned-versus-actual outline of one exercise of a finished session.
class ExerciseRecord {
  const ExerciseRecord(this.id, this.sets, {this.restSec});
  final String id;
  final List<SetRecord> sets;

  /// Rest after each set that the routine prescribed for this exercise when the session ended.
  final int? restSec;

  Map<String, dynamic> toJson() => {
        'id': id,
        's': [for (final s in sets) s.toJson()],
        if (restSec != null) 'rs': restSec,
      };

  factory ExerciseRecord.fromJson(Map<String, dynamic> j) => ExerciseRecord(
        j['id'] as String,
        [for (final s in (j['s'] as List? ?? const [])) SetRecord.fromJson((s as Map).cast<String, dynamic>())],
        restSec: (j['rs'] as num?)?.toInt(),
      );
}
