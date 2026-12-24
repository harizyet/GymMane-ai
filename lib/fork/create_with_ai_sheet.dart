import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../screens/plan_import_sheet.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../widgets/glass.dart';
import '../widgets/ui_kit.dart';
import 'fork_strings.dart';
import 'planner_client.dart';

Future<void> showCreateWithAiSheet(BuildContext context) => showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _CreateWithAiSheet(),
    );

class _CreateWithAiSheet extends StatefulWidget {
  const _CreateWithAiSheet();

  @override
  State<_CreateWithAiSheet> createState() => _CreateWithAiSheetState();
}

class _CreateWithAiSheetState extends State<_CreateWithAiSheet> {
  final _client = PlannerClient();
  int _minutes = 30;
  int _sessions = 1;
  bool _noAnchors = false;
  bool _noOverhead = false;
  bool _busy = false;
  PlannerDraft? _draft;

  Future<void> _generate() async {
    setState(() {
      _busy = true;
      _draft = null;
    });
    final d = await _client.generate(
      minutes: _minutes,
      sessions: _sessions,
      place: fit.activePlace,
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

  Future<void> _review() async {
    final d = _draft;
    if (d == null) return;
    final r = await _client.accept(d.id);
    if (!mounted) return;
    if (r.plan == null) {
      setState(() => _draft = PlannerDraft(d.id, 'unavailable', d.days, const [], r.error));
      return;
    }
    final nav = Navigator.of(context);
    nav.pop();
    // The normal import sheet previews and commits; nothing is written until its Apply.
    if (nav.context.mounted) await showPlanImportSheet(nav.context, text: r.plan);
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
    final msg = d == null ? null : _message(d);
    Widget stepper(String label, int v, int lo, int hi, int step, void Function(int) set) => Row(children: [
          Expanded(child: Text(label, style: TextStyle(color: gc.text, fontSize: 14))),
          IconButton(
            tooltip: '−',
            onPressed: v - step < lo ? null : () => setState(() => set(v - step)),
            icon: Icon(PhosphorIconsBold.minus, color: gc.text, size: 18),
          ),
          SizedBox(width: 36, child: Center(child: Text('$v', style: TextStyle(color: gc.text, fontSize: 16)))),
          IconButton(
            tooltip: '+',
            onPressed: v + step > hi ? null : () => setState(() => set(v + step)),
            icon: Icon(PhosphorIconsBold.plus, color: gc.text, size: 18),
          ),
        ]);
    return Container(
      padding: sheetPad(context).add(EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom)),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      decoration: sheetDecoration(gc),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          SheetTitle(ForkStrings.aiCreate, subtitle: ForkStrings.aiSource),
          const SizedBox(height: 14),
          Text(ForkStrings.aiPlace(fit.activePlace?.name), style: TextStyle(color: gc.textSecondary, fontSize: 13)),
          const SizedBox(height: 10),
          stepper(ForkStrings.aiMinutes, _minutes, 10, 120, 5, (v) => _minutes = v),
          stepper(ForkStrings.aiSessions, _sessions, 1, 7, 1, (v) => _sessions = v),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            Pill(
              label: ForkStrings.aiNoAnchors,
              bg: _noAnchors ? gc.ember : gc.bgRaised2,
              fg: _noAnchors ? gc.onEmber : gc.textSecondary,
              onTap: () => setState(() => _noAnchors = !_noAnchors),
              hPad: 14,
              vPad: 8,
              fontSize: 13,
            ),
            Pill(
              label: ForkStrings.aiNoOverhead,
              bg: _noOverhead ? gc.ember : gc.bgRaised2,
              fg: _noOverhead ? gc.onEmber : gc.textSecondary,
              onTap: () => setState(() => _noOverhead = !_noOverhead),
              hPad: 14,
              vPad: 8,
              fontSize: 13,
            ),
          ]),
          const SizedBox(height: 16),
          if (_busy)
            Row(children: [
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 12),
              Expanded(child: Text(ForkStrings.aiWorking, style: TextStyle(color: gc.textSecondary))),
            ])
          else
            Pill(
              label: ForkStrings.aiGenerate,
              bg: gc.ember,
              fg: gc.onEmber,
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
          if (d != null && d.ready) ...[
            const SizedBox(height: 16),
            for (final day in d.days) ...[
              Text('${day.name} · ${ForkStrings.aiEstimate(day.minutes)}',
                  style: TextStyle(color: gc.text, fontWeight: FontWeight.w600)),
              for (final e in day.exercises) Text('• $e', style: TextStyle(color: gc.textSecondary, fontSize: 13)),
              const SizedBox(height: 10),
            ],
            Pill(
              label: ForkStrings.aiReview,
              bg: gc.ember,
              fg: gc.onEmber,
              onTap: _review,
              hPad: 18,
              vPad: 10,
              fontSize: 14,
            ),
          ],
        ]),
      ),
    );
  }
}
