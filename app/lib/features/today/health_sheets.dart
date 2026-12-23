import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/services/step_counter.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:aurafit/widgets/wheels.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The sheets for water, steps and weight (PRD N5, D3), shared by Today,
// Train and Progress. Each one hands what it saved to `onUndo`. They open
// over the tab bar, so an Undo bar never covers their buttons.

/// Water in one tap per container, and the glasses logged on [day].
Future<void> showWaterSheet(
  BuildContext context,
  WidgetRef ref, {
  required DateTime day,
  required List<HealthSampleRow> samples,
  required int goalMl,
  required ValueChanged<UndoAction> onUndo,
}) async {
  final log = ref.read(logRepositoryProvider);
  final sofar = samples.fold<double>(0, (all, s) => all + s.value).round();
  // One tap does it, however quick the second.
  var busy = false;
  Future<void> once(
    BuildContext sheet,
    Future<(UndoAction, bool)> Function() work,
  ) async {
    if (busy) return;
    busy = true;
    final done = await work();
    if (sheet.mounted) closeIfOpen(sheet, done);
  }

  final done = await showAuraSheet<(UndoAction, bool)>(
    context,
    says: 'Keep sipping!',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(
          'Log water',
          trailing: Text(
            '${formatDecimal(sofar / 1000)} of ${formatLitres(goalMl)}',
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Tap a size to add it at once.',
          style: AuraType.body(16, color: AuraColors.soft),
        ),
        const SizedBox(height: 14),
        _Cups(
          onPick: (ml) => once(
            context,
            () async => (await log.addWater(day: day, ml: ml), true),
          ),
        ),
        if (samples.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Logged', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          for (final sample in samples)
            _Glass(
              sample: sample,
              onRemove: () => once(
                context,
                () async => (await log.deleteHealthSample(sample), false),
              ),
            ),
        ],
      ],
    ),
  );
  if (done == null) return;
  final (undo, added) = done;
  if (added) StageHand.feedWhenBack(drop: true);
  onUndo(undo);
}

class _Glass extends StatelessWidget {
  const _Glass({required this.sample, required this.onRemove});

  final HealthSampleRow sample;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const AuraIcon(AuraIcons.drop, size: 20),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          '${sample.value.round()} ml',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      IconButton(
        tooltip: 'Remove glass',
        onPressed: onRemove,
        icon: const AuraIcon(AuraIcons.close, size: 20, color: AuraColors.ink),
      ),
    ],
  );
}

/// The sizes, drawn as the glasses they are.
class _Cups extends StatelessWidget {
  const _Cups({required this.onPick});

  final ValueChanged<int> onPick;

  static const _sizes = <(int, String, Size, double)>[
    (150, 'Cup', Size(28, 22), 0.62),
    (250, 'Glass', Size(30, 36), 0.66),
    (350, 'Mug', Size(34, 34), 0.68),
    (500, 'Bottle', Size(32, 50), 0.78),
    (750, 'Shaker', Size(36, 56), 0.74),
    (1000, 'Big bottle', Size(38, 62), 0.8),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 8.0;
      final width = (box.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (ml, name, size, level) in _sizes)
            SizedBox(
              width: width,
              child: AuraCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(6, 14, 6, 11),
                label: 'Add $ml ml, $name',
                onTap: () {
                  HapticFeedback.lightImpact().ignore();
                  onPick(ml);
                },
                child: ExcludeSemantics(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 62,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: CustomPaint(
                            size: size,
                            painter: _CupPainter(level),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '+$ml ml',
                        maxLines: 1,
                        style: AuraType.tall(
                          19,
                          color: AuraColors.ink,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AuraType.body(
                          13,
                          height: 1.2,
                          color: AuraColors.soft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _CupPainter extends CustomPainter {
  const _CupPainter(this.level);

  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas
      ..drawPath(
        Path()
          ..moveTo(3, h * (1 - level))
          ..lineTo(w - 3, h * (1 - level))
          ..lineTo(w - 7, h - 3)
          ..lineTo(7, h - 3)
          ..close(),
        Paint()..color = AuraColors.volt,
      )
      ..drawPath(
        Path()
          ..moveTo(2, 2)
          ..lineTo(w - 2, 2)
          ..lineTo(w - 6, h - 2)
          ..lineTo(6, h - 2)
          ..close(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeJoin = StrokeJoin.round
          ..color = AuraColors.ink,
      );
  }

  @override
  bool shouldRepaint(_CupPainter old) => old.level != level;
}

/// Steps walked on [day], on a wheel, so no keyboard is needed. What's set
/// here is the last word: the phone only adds what's walked after it, and
/// steps removed stay off until its count is asked for again.
Future<void> showStepsSheet(
  BuildContext context,
  WidgetRef ref, {
  required DateTime day,
  required DaySummary summary,
  required int goal,
  required ValueChanged<UndoAction> onUndo,
}) async {
  final log = ref.read(logRepositoryProvider);
  final counting = ref.read(stepStatusProvider).value?.counting ?? false;
  final by = summary.stepsBy;
  final own = by == StepsBy.hand || by == StepsBy.removed;
  var phones = false;
  final undo = await _showWheelSheet(
    context,
    title: 'Steps walked',
    trailing: 'Goal ${formatWhole(goal)}',
    note: !counting
        ? 'Set how many you walked.'
        : switch (by) {
            StepsBy.hand =>
              'You set these. Your phone adds what you walk after that.',
            StepsBy.removed =>
              'You removed these, so your phone leaves them alone.',
            _ => 'Your phone counts these. Set them yourself if it’s wrong.',
          },
    says: 'One more lap?',
    unit: 'steps',
    steps: [for (var s = 500; s <= 30000; s += 500) s.toDouble()],
    start: summary.steps > 0 ? summary.steps.toDouble() : 6000,
    max: 100000,
    save: 'Save steps',
    onSave: (v) => log.setStepsForDay(day: day, steps: v.round()),
    links: [
      if (summary.steps > 0) ('Remove steps', () => log.removeSteps(day: day)),
      if (counting && own)
        (
          'Use my phone’s count',
          () {
            phones = true;
            return log.usePhoneSteps(day: day);
          },
        ),
    ],
  );
  if (undo == null) return;
  // It's asked for now, not at the next look in a few minutes.
  if (phones && context.mounted) ref.invalidate(phoneStepsProvider);
  onUndo(undo);
}

/// The weigh-in for [day], on a wheel. Starts from [existing], or from
/// [startKg] when there's none yet. Josh shuts his eyes for this one.
Future<void> showWeightSheet(
  BuildContext context,
  WidgetRef ref, {
  required DateTime day,
  required WeightLogRow? existing,
  required double startKg,
  required ValueChanged<UndoAction> onUndo,
}) async {
  final log = ref.read(logRepositoryProvider);
  final undo = await _showWheelSheet(
    context,
    title: 'Weigh-in',
    trailing: existing == null
        ? null
        : 'Now ${formatDecimal(existing.weightKg)} kg',
    says: 'I’m not looking!',
    shy: true,
    unit: 'kg',
    places: 1,
    steps: [for (var tenths = 350; tenths <= 1600; tenths++) tenths / 10],
    start: existing?.weightKg ?? startKg,
    above: 20,
    max: 400,
    save: 'Save weight',
    onSave: (v) => log.saveWeightForDay(day: day, weightKg: v),
    links: [
      if (existing != null)
        ('Remove weigh-in', () => log.deleteWeightLog(existing)),
    ],
  );
  if (undo == null) return;
  onUndo(undo);
}

/// What a sheet's quieter button says, and does.
typedef _Link = (String, Future<UndoAction> Function());

/// A sheet with one wheel, a button to save it, and [links] under that for
/// what else can be done with what's there.
Future<UndoAction?> _showWheelSheet(
  BuildContext context, {
  required String title,
  required String? trailing,
  required String says,
  required String unit,
  required List<double> steps,
  required double start,
  required double max,
  required String save,
  required Future<UndoAction> Function(double value) onSave,
  required List<_Link> links,
  String? note,
  bool shy = false,
  int places = 0,
  double above = 0,
}) => showAuraSheet<UndoAction>(
  context,
  says: says,
  shy: shy,
  builder: (context) => _WheelSheet(
    title: title,
    trailing: trailing,
    note: note,
    save: save,
    onSave: onSave,
    links: links,
    start: start,
    wheel: (value, onChanged) => SpinWheel(
      steps: steps,
      value: value,
      unit: unit,
      places: places,
      above: above,
      max: max,
      onChanged: onChanged,
    ),
  ),
);

class _WheelSheet extends StatefulWidget {
  const _WheelSheet({
    required this.title,
    required this.trailing,
    required this.note,
    required this.save,
    required this.onSave,
    required this.links,
    required this.start,
    required this.wheel,
  });

  final String title;
  final String? trailing;
  final String? note;
  final String save;
  final Future<UndoAction> Function(double value) onSave;
  final List<_Link> links;
  final double start;
  final Widget Function(double value, ValueChanged<double> onChanged) wheel;

  @override
  State<_WheelSheet> createState() => _WheelSheetState();
}

class _WheelSheetState extends State<_WheelSheet> {
  late double _value = widget.start;
  bool _busy = false;

  Future<void> _close(Future<UndoAction> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    final undo = await work();
    if (mounted) closeIfOpen(context, undo);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHead(
        widget.title,
        trailing: widget.trailing == null ? null : Text(widget.trailing!),
      ),
      if (widget.note != null) ...[
        const SizedBox(height: 5),
        Text(widget.note!, style: AuraType.body(16, color: AuraColors.soft)),
      ],
      const SizedBox(height: 14),
      widget.wheel(_value, (v) => setState(() => _value = v)),
      const SizedBox(height: 16),
      AuraKey(
        widget.save,
        onPressed: _busy ? null : () => _close(() => widget.onSave(_value)),
      ),
      if (widget.links.isNotEmpty) const SizedBox(height: 4),
      for (final (label, work) in widget.links)
        AuraKey(
          label,
          tone: KeyTone.link,
          onPressed: _busy ? null : () => _close(work),
        ),
    ],
  );
}
