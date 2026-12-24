import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../catalog/exercise_catalog.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../widgets/glass.dart';
import '../widgets/photo_source_sheet.dart';
import '../widgets/ui_kit.dart';
import 'fork_strings.dart';
import 'scan_client.dart';
import 'scan_level.dart';
import 'scan_models.dart';

typedef ScanPicker = Future<({Uint8List bytes, String mime})?> Function(BuildContext context);

Future<({Uint8List bytes, String mime})?> pickScanPhoto(BuildContext context) async {
  final source = await pickPhotoSource(context);
  if (source == null) return null;
  try {
    // Phone photos are large; 1600 px keeps the board legible and the upload small.
    final shot = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 88, requestFullMetadata: false);
    if (shot == null) return null;
    final bytes = await shot.readAsBytes();
    final p = shot.path.toLowerCase();
    return (bytes: bytes, mime: p.endsWith('.png') ? 'image/png' : p.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
  } catch (_) {
    return null;
  }
}

/// Scan Workout. [day] set means the workout is being logged for an earlier day (retrospective logging).
Future<void> showScanWorkoutSheet(BuildContext context, {DateTime? day, ScanClient? client, ScanPicker? pick}) => showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ScanWorkoutSheet(day: day, client: client, pick: pick),
    );

class ScanWorkoutSheet extends StatefulWidget {
  const ScanWorkoutSheet({super.key, this.day, this.client, this.pick});
  final DateTime? day;
  final ScanClient? client;
  final ScanPicker? pick;

  @override
  State<ScanWorkoutSheet> createState() => _ScanWorkoutSheetState();
}

class _ScanWorkoutSheetState extends State<ScanWorkoutSheet> {
  late final ScanClient _client = widget.client ?? ScanClient();
  final _title = TextEditingController();
  final _paste = TextEditingController();
  final _transcript = TextEditingController();
  bool _busy = false;
  bool _pasting = false;
  String? _error;
  ScanResult? _result;
  final _confirmed = <String>{};
  String _level = 'white';

  @override
  void initState() {
    super.initState();
    ScanLevel.instance.ensureLoaded().then((_) {
      if (!mounted) return;
      _level = ScanLevel.instance.value.value;
      _p?.level = _level;
      setState(() {});
    });
  }

  ScanProgramme? get _p => _result?.programme;

  @override
  void dispose() {
    _title.dispose();
    _paste.dispose();
    _transcript.dispose();
    super.dispose();
  }

  String _failure(ScanFailure f) => switch (f.kind) {
        'busy' => ForkStrings.scanBusy,
        'offline' => ForkStrings.scanOffline,
        'unreadable' => ForkStrings.scanUnreadable,
        _ => ForkStrings.scanUnavailable,
      };

  Future<void> _run(Future<ScanResult> Function() job) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await job();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _result = r;
        r.programme.level = _level;
        _relink(r.programme);
        _title.text = r.programme.title;
        _transcript.text = r.transcript;
        _pasting = false;
      });
    } on ScanFailure catch (f) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _failure(f);
        });
      }
    }
  }

  Future<void> _scan() async {
    final shot = await (widget.pick ?? pickScanPhoto)(context);
    if (shot == null || !mounted) return;
    await _run(() => _client.scanImage(shot.bytes, mime: shot.mime));
  }

  /// An exercise created from an earlier class is already in the library: link it instead of listing it as new.
  void _relink(ScanProgramme p) {
    void walk(ScanItem i) {
      if (i.chosenId == null && !i.isText && i.name.isNotEmpty) {
        final found = fit.matchExerciseByName(i.name);
        if (found != null && fit.isCustom(found.id)) i.chosenId = found.id;
      }
      i.alternatives.forEach(walk);
    }

    for (final s in p.sections) {
      s.items.forEach(walk);
    }
  }

  Future<Exercise?> _findInLibrary(String start) {
    final q = TextEditingController(text: start);
    return showDialog<Exercise>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final gc = ctx.gc;
        final text = q.text.trim().toLowerCase();
        final hits = text.isEmpty
            ? <Exercise>[]
            : [for (final e in fit.allExercises) if (e.name.toLowerCase().contains(text)) e].take(12).toList();
        return AlertDialog(
          backgroundColor: gc.bgRaised,
          title: Text(ForkStrings.scanFind, style: TextStyle(color: gc.text)),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: q, autofocus: true, onChanged: (_) => set(() {})),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final e in hits) ListTile(dense: true, title: Text(e.name, style: TextStyle(color: gc.text)), onTap: () => Navigator.pop(ctx, e)),
                ]),
              ),
            ]),
          ),
        );
      }),
    );
  }

  Future<void> _edit(ScanItem it) async {
    final name = TextEditingController(text: it.name);
    final amount = TextEditingController(text: it.amount ?? '');
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final gc = ctx.gc;
        return AlertDialog(
          backgroundColor: gc.bgRaised,
          title: Text(ForkStrings.scanEdit, style: TextStyle(color: gc.text)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(it.raw, style: TextStyle(color: gc.textTertiary, fontSize: 12)),
              const SizedBox(height: 10),
              TextField(controller: name, decoration: InputDecoration(labelText: ForkStrings.scanName), onChanged: (_) => it.chosenId = null),
              TextField(controller: amount, decoration: InputDecoration(labelText: ForkStrings.scanAmount)),
              const SizedBox(height: 10),
              Pill(
                label: ForkStrings.scanFind,
                bg: gc.bgRaised2,
                fg: gc.textSecondary,
                onTap: () async {
                  final e = await _findInLibrary(name.text);
                  if (e != null) {
                    set(() {
                      it.chosenId = e.id;
                      name.text = e.name;
                    });
                  }
                },
                hPad: 12,
                vPad: 7,
                fontSize: 12.5,
              ),
              if (it.chosenId == null) ...[
                const SizedBox(height: 12),
                Text(ForkStrings.scanType, style: TextStyle(color: gc.textSecondary, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final m in const ['reps', 'time', 'cardio'])
                    Pill(
                      label: ForkStrings.scanTypeName(m),
                      bg: it.mode == m ? gc.ember : gc.bgRaised2,
                      fg: it.mode == m ? gc.onEmber : gc.textSecondary,
                      onTap: () => set(() => it.mode = m),
                      hPad: 12,
                      vPad: 6,
                      fontSize: 12.5,
                    ),
                ]),
                const SizedBox(height: 10),
                Text(ForkStrings.scanMuscle, style: TextStyle(color: gc.textSecondary, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final m in kMuscles)
                    Pill(
                      label: m.label,
                      bg: it.muscle == m.id ? gc.ember : gc.bgRaised2,
                      fg: it.muscle == m.id ? gc.onEmber : gc.textSecondary,
                      onTap: () => set(() => it.muscle = m.id),
                      hPad: 10,
                      vPad: 5,
                      fontSize: 12,
                    ),
                ]),
                const SizedBox(height: 10),
                Text(ForkStrings.scanGear, style: TextStyle(color: gc.textSecondary, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final g in kEquipment)
                    Pill(
                      label: g,
                      bg: it.equipment == g ? gc.ember : gc.bgRaised2,
                      fg: it.equipment == g ? gc.onEmber : gc.textSecondary,
                      onTap: () => set(() => it.equipment = g),
                      hPad: 10,
                      vPad: 5,
                      fontSize: 12,
                    ),
                ]),
              ],
              if (it.candidates.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in it.candidates)
                    Pill(
                      label: c.name,
                      bg: it.chosenId == c.id ? gc.ember : gc.bgRaised2,
                      fg: it.chosenId == c.id ? gc.onEmber : gc.textSecondary,
                      onTap: () => set(() {
                        it.chosenId = c.id;
                        name.text = c.name;
                      }),
                      hPad: 12,
                      vPad: 7,
                      fontSize: 12.5,
                    ),
                ]),
              ],
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () {
                it.removed = true;
                Navigator.pop(ctx);
              },
              child: Text(ForkStrings.scanRemove),
            ),
            TextButton(
              onPressed: () {
                it.name = name.text.trim().isEmpty ? it.name : name.text.trim();
                final a = amount.text.trim();
                it.amount = a.isEmpty ? null : a;
                Navigator.pop(ctx);
              },
              child: Text(ForkStrings.scanDone),
            ),
          ],
        );
      }),
    );
    if (mounted) setState(() {});
  }

  /// Builds the routine and returns it, or null if nothing is left to run.
  Routine? _save() {
    final p = _p;
    if (p == null || p.itemCount == 0) return null;
    p.title = _title.text.trim();
    final d = widget.day ?? DateTime.now();
    final base = p.title.isEmpty ? ForkStrings.scanTitle : p.title;
    final name = '$base · ${d.month}/${d.day}';
    fit.applyPlan([p.toPlan(name: name, group: ForkStrings.scanGroup)], copies: true);
    final made = fit.routinesInGroup(ForkStrings.scanGroup).where((r) => r.name == name);
    return made.isEmpty ? null : made.last;
  }

  void _finish(void Function(Routine r) then) {
    final r = _save();
    if (r == null) return;
    final nav = Navigator.of(context);
    nav.pop();
    then(r);
  }

  Future<void> _logAfter() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
        context: context, initialDate: widget.day ?? now, firstDate: now.subtract(const Duration(days: 366)), lastDate: now);
    if (picked == null || !mounted) return;
    _finish((r) => fit.startRoutine(r, on: picked));
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final p = _p;
    return Container(
      padding: sheetPad(context).add(EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom)),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
      decoration: sheetDecoration(gc),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          SheetTitle(ForkStrings.scanTitle, subtitle: ForkStrings.scanHint),
          const SizedBox(height: 14),
          if (_busy)
            Row(children: [
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 12),
              Expanded(child: Text(ForkStrings.scanReading, style: TextStyle(color: gc.textSecondary))),
            ])
          else if (p == null) ..._pickStage(gc)
          else ..._review(gc, p),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: gc.warn, fontSize: 13)),
          ],
        ]),
      ),
    );
  }

  List<Widget> _pickStage(GymColors gc) => [
        Wrap(spacing: 8, runSpacing: 8, children: [
          Pill(label: ForkStrings.scanPhoto, bg: gc.ember, fg: gc.onEmber, onTap: _scan, hPad: 18, vPad: 10, fontSize: 14),
          Pill(
              label: ForkStrings.scanPaste,
              bg: gc.bgRaised2,
              fg: gc.textSecondary,
              onTap: () => setState(() => _pasting = !_pasting),
              hPad: 14,
              vPad: 10,
              fontSize: 13),
        ]),
        if (_pasting) ...[
          const SizedBox(height: 12),
          TextField(controller: _paste, minLines: 5, maxLines: 10, decoration: const InputDecoration(border: OutlineInputBorder())),
          const SizedBox(height: 10),
          Pill(
              label: ForkStrings.scanRead,
              bg: gc.ember,
              fg: gc.onEmber,
              onTap: () => _run(() => _client.parseText(_paste.text)),
              hPad: 16,
              vPad: 9,
              fontSize: 13.5),
        ],
      ];

  Widget _chip(GymColors gc, String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
      );

  Widget _row(GymColors gc, ScanItem it, int sets) {
    final status = it.chosenId != null
        ? _chip(gc, ForkStrings.scanMatched, gc.bgRaised2, gc.textSecondary)
        : it.needsCheck
            ? _chip(gc, ForkStrings.scanCheck, gc.ember, gc.onEmber)
            : _chip(gc, ForkStrings.scanNew, gc.bgRaised2, gc.textTertiary);
    return InkWell(
      onTap: () => _edit(it),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 78,
            child: Text(it.prescription.isEmpty ? '–' : it.prescription,
                style: TextStyle(color: it.ambiguous ? gc.warn : gc.textSecondary, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(it.name, style: TextStyle(color: gc.text, fontSize: 14)),
              if (it.hasLevels)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 2),
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final l in ScanLevel.all)
                      Pill(
                        label: '${ForkStrings.scanLevelName(l)} ${it.levelAmount(l)}',
                        bg: (it.levelPick ?? it.level) == l ? gc.ember : gc.bgRaised2,
                        fg: (it.levelPick ?? it.level) == l ? gc.onEmber : gc.textSecondary,
                        onTap: () => setState(() {
                          it.levelPick = l;
                          it.setLevels.clear();
                        }),
                        hPad: 10,
                        vPad: 5,
                        fontSize: 12,
                      ),
                  ]),
                ),
              if (it.hasLevels && sets > 1)
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (var r = 0; r < sets; r++)
                    Pill(
                      label: '${r + 1} · ${ForkStrings.scanLevelName(it.levelOfSet(r))} ${it.amountAt(r)}',
                      bg: gc.bgRaised2,
                      fg: gc.textSecondary,
                      // tap steps this set down a level (black, grey, white, back to black)
                      onTap: () => setState(() {
                        const next = {'black': 'grey', 'grey': 'white', 'white': 'black'};
                        it.setLevels[r] = next[it.levelOfSet(r)]!;
                      }),
                      hPad: 10,
                      vPad: 5,
                      fontSize: 12,
                    ),
                ]),
              if (it.isHangingCore && !it.hasVUp)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Pill(
                    label: ForkStrings.scanAddVUp,
                    bg: gc.bgRaised2,
                    fg: gc.textSecondary,
                    onTap: () => setState(() {
                      final v = fit.matchExerciseByName('V-Up');
                      it.alternatives.add(ScanItem(
                        raw: 'V-Up',
                        name: v?.name ?? 'V-Up',
                        nameRaw: 'V-Up',
                        amount: it.chosenAmount,
                        unit: it.unit,
                        matchStatus: v == null ? 'new' : 'exact',
                        candidates: v == null ? const [] : [(id: v.id, name: v.name, score: 1.0)],
                      ));
                    }),
                    hPad: 10,
                    vPad: 5,
                    fontSize: 12,
                  ),
                ),
              if (it.hasOptions)
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 2),
                  child: Wrap(spacing: 8, children: [
                    for (var i = 0; i < 2; i++)
                      Pill(
                        label: it.optionLabel(i),
                        bg: it.pick == i ? gc.ember : gc.bgRaised2,
                        fg: it.pick == i ? gc.onEmber : gc.textSecondary,
                        onTap: () => setState(() => it.pick = i),
                        hPad: 12,
                        vPad: 6,
                        fontSize: 12.5,
                      ),
                  ]),
                ),
              if (it.ambiguous) Text(ForkStrings.scanEachSide, style: TextStyle(color: gc.warn, fontSize: 11.5)),
              if (it.note.isNotEmpty) Text(it.note, style: TextStyle(color: gc.textTertiary, fontSize: 11.5)),
              if (it.alternatives.isNotEmpty)
                Text('or ${it.alternatives.map((a) => a.raw).join(' / ')}', style: TextStyle(color: gc.textTertiary, fontSize: 11.5)),
            ]),
          ),
          const SizedBox(width: 8),
          status,
        ]),
      ),
    );
  }

  List<Widget> _review(GymColors gc, ScanProgramme p) {
    final pending = [for (final t in p.terms) if (!_confirmed.contains(t.abbr)) t];
    return [
      TextField(controller: _title, decoration: InputDecoration(labelText: ForkStrings.scanName)),
      const SizedBox(height: 6),
      Text('${p.itemCount} · ${ForkStrings.scanToCheck(p.toCheck)}', style: TextStyle(color: gc.textSecondary, fontSize: 12.5)),
      if (p.newCount > 0) Text(ForkStrings.scanNewCount(p.newCount), style: TextStyle(color: gc.textTertiary, fontSize: 12)),
      if (p.hasLevels) ...[
        const SizedBox(height: 12),
        Text(ForkStrings.scanLevel, style: TextStyle(color: gc.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(children: [
          for (final l in const ['white', 'grey', 'black']) ...[
            Pill(
              label: ForkStrings.scanLevelName(l),
              bg: p.level == l ? gc.ember : gc.bgRaised2,
              fg: p.level == l ? gc.onEmber : gc.textSecondary,
              onTap: () {
                setState(() {
                  _level = l;
                  p.level = l;
                  for (final sec in p.sections) {
                    for (final i in sec.items) {
                      i.setLevels.clear();
                      i.levelPick = null; // changing the programme level restarts every line from it
                    }
                  }
                });
                ScanLevel.instance.set(l);
              },
              hPad: 14,
              vPad: 8,
              fontSize: 13,
            ),
            const SizedBox(width: 8),
          ],
        ]),
        const SizedBox(height: 4),
        Text(ForkStrings.scanLevelHint, style: TextStyle(color: gc.textTertiary, fontSize: 11.5)),
      ],
      if (pending.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(ForkStrings.scanTerms, style: TextStyle(color: gc.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in pending)
            Pill(
              label: '${t.abbr} = ${t.meaning}  ✓',
              bg: gc.bgRaised2,
              fg: gc.textSecondary,
              onTap: () async {
                await _client.learnTerm(t.abbr, t.meaning);
                if (mounted) setState(() => _confirmed.add(t.abbr));
              },
              hPad: 12,
              vPad: 7,
              fontSize: 12.5,
            ),
        ]),
      ],
      for (final s in p.sections) ...[
        const SizedBox(height: 14),
        Text(s.heading, style: TextStyle(color: gc.text, fontWeight: FontWeight.w700, fontSize: 14.5)),
        for (final it in s.items)
          if (!it.removed && !it.isText) _row(gc, it, s.kind == 'rounds' ? (s.rounds ?? 1) : 1),
      ],
      if (p.notes.isNotEmpty) ...[
        const SizedBox(height: 10),
        for (final n in p.notes) Text(n, style: TextStyle(color: gc.textTertiary, fontSize: 12)),
      ],
      if (p.unparsed.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(ForkStrings.scanUnparsed, style: TextStyle(color: gc.warn, fontSize: 12)),
        for (final n in p.unparsed) Text('· $n', style: TextStyle(color: gc.textSecondary, fontSize: 12)),
      ],
      const SizedBox(height: 12),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(ForkStrings.scanTranscript, style: TextStyle(color: gc.textSecondary, fontSize: 13)),
        children: [
          TextField(controller: _transcript, minLines: 4, maxLines: 12),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Pill(
                label: ForkStrings.scanReread,
                bg: gc.bgRaised2,
                fg: gc.textSecondary,
                onTap: () => _run(() => _client.parseText(_transcript.text, scanId: _result?.id)),
                hPad: 14,
                vPad: 8,
                fontSize: 13),
          ),
        ],
      ),
      Text(ForkStrings.scanClassNote, style: TextStyle(color: gc.textTertiary, fontSize: 12)),
      const SizedBox(height: 14),
      Wrap(spacing: 8, runSpacing: 8, children: [
        Pill(
          label: widget.day == null ? ForkStrings.scanStart : ForkStrings.scanLog,
          bg: gc.ember,
          fg: gc.onEmber,
          onTap: () => _finish((r) => fit.startRoutine(r, on: widget.day)),
          hPad: 18,
          vPad: 10,
          fontSize: 14,
        ),
        if (widget.day == null)
          Pill(label: ForkStrings.scanLogAfter, bg: gc.bgRaised2, fg: gc.textSecondary, onTap: _logAfter, hPad: 14, vPad: 10, fontSize: 13),
        Pill(
          label: ForkStrings.scanSave,
          bg: gc.bgRaised2,
          fg: gc.textSecondary,
          onTap: () {
            if (_save() != null) Navigator.of(context).pop();
          },
          hPad: 14,
          vPad: 10,
          fontSize: 13,
        ),
      ]),
    ];
  }
}
