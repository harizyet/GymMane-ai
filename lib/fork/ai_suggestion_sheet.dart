import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../catalog/exercise_catalog.dart';
import '../models/place.dart';
import '../services/plan_share.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../widgets/glass.dart';
import '../widgets/ui_kit.dart';
import 'fork_strings.dart';
import 'planner_client.dart';

Future<void> showAiSuggestionSheet(BuildContext context, {PlannerClient? client}) => showAppSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => AiSuggestionSheet(client: client),
);

/// One workout for today from the AI planner, started directly. The accepted plan is stored as a routine in
/// an "AI suggestions" folder (so it can be repeated), then started like any routine. Nothing is scheduled.
class AiSuggestionSheet extends StatefulWidget {
  const AiSuggestionSheet({super.key, this.client});

  final PlannerClient? client;

  @override
  State<AiSuggestionSheet> createState() => _AiSuggestionSheetState();
}

class _AiSuggestionSheetState extends State<AiSuggestionSheet> {
  late final PlannerClient _client = widget.client ?? PlannerClient();
  int _minutes = 30;
  bool _noAnchors = false;
  bool _noOverhead = false;
  bool _busy = false;
  final _goal = TextEditingController();
  // Where you are, chosen here (the app's active place is left alone): a saved place sets the gear below,
  // and the gear can be edited freely, so it works with no saved places at all.
  late String? _placeId = fit.activePlace?.id;
  late Set<String> _gear = {...?fit.activePlace?.equipment}..remove('Bodyweight');

  @override
  void initState() {
    super.initState();
    _loadGoal();
  }

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  Future<void> _loadGoal() async {
    try {
      final g = (await SharedPreferences.getInstance()).getString('ai_goal') ?? '';
      if (mounted && _goal.text.isEmpty && g.isNotEmpty) _goal.text = g;
    } catch (_) {}
  }

  Future<void> _saveGoal() async {
    try {
      (await SharedPreferences.getInstance()).setString('ai_goal', _goal.text.trim());
    } catch (_) {}
  }

  List<String> get _allGear => [...kEquipment, ...fit.customGear].where((g) => g != 'Bodyweight').toList();

  GymPlace? get _place => _gear.isEmpty
      ? null
      : GymPlace(id: _placeId ?? 'here', name: 'here', equipment: {'Bodyweight', ..._gear});

  void _changed(void Function() f) => setState(() {
    f();
    _draft = null;
    _error = null;
  });
  PlannerDraft? _draft;
  String? _error;

  Future<void> _generate() async {
    setState(() {
      _busy = true;
      _draft = null;
      _error = null;
    });
    await _saveGoal();
    final d = await _client.generate(
      goal: _goal.text,
      minutes: _minutes,
      sessions: 1,
      place: _place,
      noAnchors: _noAnchors,
      noOverhead: _noOverhead,
    );
    if (mounted) {
      setState(() {
        _busy = false;
        _draft = d;
      });
    }
  }

  Future<void> _start() async {
    final d = _draft;
    if (d == null || _busy) return;
    setState(() => _busy = true);
    final r = await _client.accept(d.id);
    if (!mounted) return;
    final plans = r.plan == null ? const <PlanRoutine>[] : parsePlan(r.plan!);
    if (plans.isEmpty) {
      setState(() {
        _busy = false;
        _error = ForkStrings.aiUnavailable;
      });
      return;
    }
    final n = DateTime.now();
    final hh = '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
    final routine = PlanRoutine(
      '${ForkStrings.aiSuggestion} · ${n.month}/${n.day} $hh',
      plans.first.items,
      group: ForkStrings.aiSuggestionGroup,
    );
    fit.applyPlan([routine], copies: true);
    final made = fit.routinesInGroup(ForkStrings.aiSuggestionGroup).where((x) => x.name == routine.name);
    if (made.isEmpty) {
      setState(() {
        _busy = false;
        _error = ForkStrings.aiUnavailable;
      });
      return;
    }
    Navigator.of(context).pop();
    fit.startRoutine(made.last);
  }

  String? _message(PlannerDraft d) => switch (d.state) {
    'ready' => null,
    'busy' => ForkStrings.aiBusy,
    'no_candidates' => ForkStrings.aiNoCandidates,
    'invalid' => ForkStrings.aiInvalid,
    _ => ForkStrings.aiUnavailable,
  };

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final d = _draft;
    final msg = _error ?? (d == null ? null : _message(d));
    Widget toggle(String label, bool on, VoidCallback tap) => Pill(
      label: label,
      bg: on ? gc.ember : gc.bgRaised2,
      fg: on ? gc.onEmber : gc.textSecondary,
      onTap: tap,
      hPad: 14,
      vPad: 8,
      fontSize: 13,
    );
    return Container(
      padding: sheetPad(context).add(EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom)),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      decoration: sheetDecoration(gc),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetTitle(ForkStrings.aiSuggestion, subtitle: ForkStrings.aiSuggestionHint),
            const SizedBox(height: 14),
            Text(ForkStrings.aiGoalLabel, style: TextStyle(color: gc.textSecondary, fontSize: 13)),
            const SizedBox(height: 6),
            TextField(
              controller: _goal,
              maxLength: 300,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => _draft == null ? null : _changed(() {}),
              style: TextStyle(color: gc.text, fontSize: 14),
              decoration: InputDecoration(
                hintText: ForkStrings.aiGoalHint,
                hintStyle: TextStyle(color: gc.textTertiary, fontSize: 14),
                helperText: ForkStrings.aiGoalNote,
                helperStyle: TextStyle(color: gc.textTertiary, fontSize: 11),
                counterText: '',
                filled: true,
                fillColor: gc.bgRaised2,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: gc.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: gc.border),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(ForkStrings.aiWhereAmI, style: TextStyle(color: gc.textSecondary, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in fit.places)
                  toggle(
                    p.name,
                    _placeId == p.id,
                    () => _changed(() {
                      _placeId = p.id;
                      _gear = {...p.equipment}..remove('Bodyweight');
                    }),
                  ),
                toggle(
                  ForkStrings.aiBodyweightOnly,
                  _gear.isEmpty,
                  () => _changed(() {
                    _placeId = null;
                    _gear = {};
                  }),
                ),
                toggle(
                  ForkStrings.aiFullGym,
                  _gear.containsAll(_allGear),
                  () => _changed(() {
                    _placeId = null;
                    _gear = {..._allGear};
                  }),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(ForkStrings.aiEquipment, style: TextStyle(color: gc.textSecondary, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in _allGear)
                  toggle(
                    g,
                    _gear.contains(g),
                    () => _changed(() {
                      _placeId = null;
                      _gear.contains(g) ? _gear.remove(g) : _gear.add(g);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(ForkStrings.aiMinutes, style: TextStyle(color: gc.text, fontSize: 14)),
                ),
                IconButton(
                  tooltip: '−',
                  onPressed: _busy || _minutes <= 10 ? null : () => setState(() => _minutes -= 5),
                  icon: Icon(PhosphorIconsBold.minus, color: gc.text, size: 18),
                ),
                SizedBox(
                  width: 36,
                  child: Center(
                    child: Text('$_minutes', style: TextStyle(color: gc.text, fontSize: 16)),
                  ),
                ),
                IconButton(
                  tooltip: '+',
                  onPressed: _busy || _minutes >= 120 ? null : () => setState(() => _minutes += 5),
                  icon: Icon(PhosphorIconsBold.plus, color: gc.text, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                toggle(ForkStrings.aiNoAnchors, _noAnchors, () => setState(() => _noAnchors = !_noAnchors)),
                toggle(
                  ForkStrings.aiNoOverhead,
                  _noOverhead,
                  () => setState(() => _noOverhead = !_noOverhead),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_busy)
              Row(
                children: [
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(ForkStrings.aiWorking, style: TextStyle(color: gc.textSecondary)),
                  ),
                ],
              )
            else
              Pill(
                label: d == null ? ForkStrings.aiGenerate : '${ForkStrings.aiGenerate} ↻',
                bg: d != null && d.ready ? gc.bgRaised2 : gc.ember,
                fg: d != null && d.ready ? gc.textSecondary : gc.onEmber,
                onTap: _generate,
                hPad: 18,
                vPad: 10,
                fontSize: 14,
              ),
            if (msg != null) ...[
              const SizedBox(height: 14),
              Text(msg, style: TextStyle(color: gc.warn, fontSize: 13)),
              for (final v in (d?.violations ?? const <String>[]).take(3))
                Text('· $v', style: TextStyle(color: gc.textSecondary, fontSize: 12)),
            ],
            if (d != null && d.ready && d.days.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                ForkStrings.aiEstimate(d.days.first.minutes),
                style: TextStyle(color: gc.text, fontWeight: FontWeight.w600),
              ),
              if (d.goalSummary.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 4),
                  child: Text(
                    ForkStrings.aiBuiltFor(d.goalSummary),
                    style: TextStyle(color: gc.ember, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              for (var i = 0; i < d.days.first.exercises.length; i++) ...[
                Text(
                  '• ${d.days.first.exercises[i]}',
                  style: TextStyle(color: gc.textSecondary, fontSize: 13),
                ),
                if (d.goalSummary.isNotEmpty && i < d.why.length && d.why[i].isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, bottom: 3),
                    child: Text(d.why[i], style: TextStyle(color: gc.textTertiary, fontSize: 11.5)),
                  ),
              ],
              for (final a in d.adjusted)
                Text('${ForkStrings.aiAdjusted}: $a', style: TextStyle(color: gc.textTertiary, fontSize: 11.5)),
              const SizedBox(height: 6),
              Text(ForkStrings.aiSuggestionSaved, style: TextStyle(color: gc.textTertiary, fontSize: 12)),
              const SizedBox(height: 12),
              if (!_busy)
                Pill(
                  label: ForkStrings.aiStart,
                  bg: gc.ember,
                  fg: gc.onEmber,
                  onTap: _start,
                  hPad: 18,
                  vPad: 10,
                  fontSize: 14,
                ),
            ],
          ],
        ),
      ),
    );
  }
}
