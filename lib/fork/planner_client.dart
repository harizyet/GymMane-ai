import 'fork_strings.dart';
import 'dart:convert';
import 'dart:typed_data';

import '../models/place.dart';
import '../services/server/transport.dart';
import '../services/server/transport_stub.dart'
    if (dart.library.js_interop) '../services/server/transport_web.dart'
    as net;

typedef PlannerSend =
    Future<Reply> Function(String method, String path, {Uint8List? body, Map<String, String> headers});

/// A draft as the planner returns it. The planner never writes GymMane state; this client only reads
/// previews and asks for an import payload, which goes through the normal import sheet.
class PlannerDraft {
  PlannerDraft(
    this.id,
    this.state,
    this.days,
    this.violations,
    this.error, {
    this.goalSummary = '',
    this.why = const [],
    this.adjusted = const [],
  });
  final String id;
  final String state; // ready, invalid, busy, unavailable, refused, no_candidates, offline
  final List<PlannerDay> days;
  final List<String> violations;
  final String? error;

  /// What the planner built this for, e.g. "HYROX · 12 weeks out · base phase" (empty with no goal).
  final String goalSummary;

  /// One line per exercise on why it is there, in the same order as the first day's exercises.
  final List<String> why;
  /// What the planner changed to make the draft fit, e.g. "shortened from 51 to 44 min". Empty when nothing.
  final List<String> adjusted;
  bool get ready => state == 'ready';
}

class PlannerDay {
  PlannerDay(this.name, this.exercises, this.minutes);
  final String name;
  final List<String> exercises; // "Name 3×10"
  final int minutes;
}

class PlannerClient {
  PlannerClient({PlannerSend? send}) : _send = send ?? net.send;
  final PlannerSend _send;

  static String newRequestId() => 'gm${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  /// Inventory from the active place. Dumbbells and kettlebells assume a pair; the planner re-checks quantities.
  static List<Map<String, dynamic>> inventoryOf(GymPlace? place) {
    if (place == null) return const [];
    return [
      for (final e in place.equipment)
        if (e != 'Bodyweight') {'equipment': e, 'qty': e == 'Dumbbell' || e == 'Kettlebell' ? 2 : 1},
    ];
  }

  Future<PlannerDraft> generate({
    required int minutes,
    required int sessions,
    required GymPlace? place,
    bool noAnchors = false,
    bool noOverhead = false,
    String? requestId,
    String goal = '',
  }) async {
    final id = requestId ?? newRequestId();
    final body = jsonEncode({
      'request_id': id,
      'constraints': {
        'minutes_per_session': minutes,
        'sessions': sessions,
        'inventory': inventoryOf(place),
        'forbid': [if (noAnchors) 'anchor', if (noOverhead) 'overhead'],
        if (goal.trim().isNotEmpty)
          'goal': goal.trim().length > 300 ? goal.trim().substring(0, 300) : goal.trim(),
      },
    });
    final r = await _send(
      'POST',
      'planner/api/ai/drafts',
      body: Uint8List.fromList(utf8.encode(body)),
      headers: const {'content-type': 'application/json'},
    );
    return _parse(id, r);
  }

  static String _goalSummary(Object? g) {
    if (g is! Map) return '';
    final parts = <String>[
      if (g['event'] is String) g['event'] as String,
      if (g['weeks'] is num) ForkStrings.aiWeeksOut((g['weeks'] as num).toInt()),
      if (g['phase'] is String) '${g['phase']}',
    ];
    return parts.join(' · ');
  }

  PlannerDraft _parse(String id, Reply r) {
    if (!r.ok || r.bytes == null) {
      return PlannerDraft(
        id,
        r.status == 0 ? 'offline' : 'unavailable',
        const [],
        const [],
        'status ${r.status}',
      );
    }
    final j = jsonDecode(utf8.decode(r.bytes!));
    if (j is! Map) return PlannerDraft(id, 'unavailable', const [], const [], 'not a planner reply');
    final days = <PlannerDay>[];
    final why = <String>[];
    final preview = j['preview'];
    if (preview is Map) {
      for (final d in (preview['days'] as List? ?? const [])) {
        final ex = <String>[];
        for (final e in (d['exercises'] as List? ?? const [])) {
          final sets = (e['sets'] as List? ?? const []);
          final first = sets.isEmpty ? null : sets.first as Map;
          final target = first == null
              ? ''
              : (first['reps'] != null ? '${first['reps']}' : '${first['sec']} s');
          ex.add('${e['name']} ${sets.length}×$target');
          if (days.isEmpty) why.add(((e['rationale'] as String?) ?? '').trim());
        }
        final total = ((d['estimate']?['total_s'] as num?) ?? 0).toInt();
        days.add(PlannerDay(d['name'] as String? ?? '', ex, (total / 60).round()));
      }
    }
    return PlannerDraft(
      (j['id'] as String?) ?? id,
      (j['state'] as String?) ?? 'unavailable',
      days,
      [for (final v in (j['violations'] as List? ?? const [])) (v as Map)['detail'].toString()],
      null,
      goalSummary: _goalSummary(j['goal']),
      why: why,
      adjusted: [for (final a in (j['adjusted'] as List? ?? const [])) '$a'],
    );
  }

  /// Asks the planner to issue the import payload for the fork. Returns the plan JSON text, or the
  /// planner's loss list as an error when the plan cannot survive the target format.
  Future<({String? plan, String? error})> accept(String draftId) async {
    final r = await _send(
      'POST',
      'planner/api/ai/drafts/$draftId/accept',
      body: Uint8List.fromList(utf8.encode(jsonEncode({'target': 'fork'}))),
      headers: const {'content-type': 'application/json'},
    );
    if (!r.ok || r.bytes == null) return (plan: null, error: 'status ${r.status}');
    final j = jsonDecode(utf8.decode(r.bytes!));
    return (plan: jsonEncode((j as Map)['plan']), error: null);
  }
}
