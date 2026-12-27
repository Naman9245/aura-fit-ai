import 'dart:async';

import 'package:aurafit/buddies/gaze.dart';
import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// How a number reads on a wheel: 1,200, 62.5.
String wheelNumber(double value) =>
    value.abs() >= 1000 && value == value.roundToDouble()
    ? formatWhole(value.round())
    : formatDecimal(value);

/// Asks for an exact number, for when the wheel's steps aren't fine enough.
/// Null when they cancel.
Future<double?> askExact(
  BuildContext context, {
  required String unit,
  required double value,
  double above = 0,
  double max = 5000,
}) => showDialog<double>(
  context: context,
  builder: (context) =>
      _ExactDialog(unit: unit, value: value, above: above, max: max),
);

class _ExactDialog extends StatefulWidget {
  const _ExactDialog({
    required this.unit,
    required this.value,
    required this.above,
    required this.max,
  });

  final String unit;
  final double value;
  final double above;
  final double max;

  @override
  State<_ExactDialog> createState() => _ExactDialogState();
}

class _ExactDialogState extends State<_ExactDialog> {
  late final TextEditingController _text = TextEditingController(
    text: formatDecimal(widget.value),
  );
  late final FocusNode _focus = FocusNode();
  String? _error;

  @override
  void initState() {
    super.initState();
    // Typing replaces the number that's there.
    _text.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _text.text.length,
    );
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _set() {
    final value = double.tryParse(_text.text.trim());
    if (value == null || value <= widget.above || value > widget.max) {
      setState(
        () => _error = widget.above > 0
            ? 'Between ${wheelNumber(widget.above)} and '
                  '${wheelNumber(widget.max)}'
            : 'Up to ${wheelNumber(widget.max)}',
      );
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('Exact ${widget.unit}'),
    content: TextField(
      controller: _text,
      focusNode: _focus,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
      ],
      decoration: InputDecoration(
        labelText: 'Amount',
        suffixText: widget.unit,
        errorText: _error,
      ),
      onSubmitted: (_) => _set(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _set, child: const Text('Set')),
    ],
  );
}

/// What both wheels do: keep to their steps, tick in the hand, and tell
/// Josh where the numbers are going.
mixin _WheelState<T extends StatefulWidget> on State<T> {
  late FixedExtentScrollController wheel;
  late List<double> steps;
  bool _moving = false;
  double _last = 0;

  List<double> get wantedSteps;
  double get value;
  ValueChanged<double> get onChanged;

  void setUpWheel() {
    steps = _with(value);
    wheel = FixedExtentScrollController(initialItem: indexOf(value))
      ..addListener(_watch);
  }

  // A number between two steps gets its own place on the wheel.
  List<double> _with(double value) {
    final all = wantedSteps;
    if (all.any((v) => (v - value).abs() < 0.001)) return all;
    return [...all, value]..sort();
  }

  void followValue() {
    if ((steps[_shownIndex] - value).abs() < 0.001) return;
    steps = _with(value);
    final to = indexOf(value);
    if (wheel.hasClients && wheel.selectedItem != to) {
      _moving = true;
      wheel.jumpToItem(to);
      _moving = false;
    }
  }

  int get _shownIndex => indexOf(value);

  int indexOf(double value) {
    var best = 0;
    for (var i = 1; i < steps.length; i++) {
      if ((steps[i] - value).abs() < (steps[best] - value).abs()) best = i;
    }
    return best;
  }

  void picked(int index) {
    if (_moving) return;
    unawaited(HapticFeedback.selectionClick());
    onChanged(steps[index]);
  }

  void go(int index) {
    if (index < 0 || index >= steps.length) return;
    if (!wheel.hasClients) return onChanged(steps[index]);
    unawaited(
      wheel.animateToItem(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  /// Which way the numbers move on the screen, for his eyes.
  Offset along(double by);

  void _watch() {
    if (!wheel.hasClients || !mounted) return;
    final now = wheel.offset;
    final by = now - _last;
    _last = now;
    if (by.abs() < 0.5) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    Gaze.now.lookAt(
      box.localToGlobal(box.size.center(Offset.zero)) + along(by),
      hold: 0.7,
    );
  }

  void tidyWheel() => wheel
    ..removeListener(_watch)
    ..dispose();
}

/// A tall wheel of numbers to spin, with the picked one in a blue band. Tap
/// the picked number to type an exact one.
class SpinWheel extends StatefulWidget {
  const SpinWheel({
    super.key,
    required this.steps,
    required this.value,
    required this.unit,
    required this.onChanged,
    this.places = 0,
    this.above = 0,
    this.max = 5000,
  });

  final List<double> steps;
  final double value;
  final String unit;
  final ValueChanged<double> onChanged;

  /// Digits after the point that always show, so weights line up.
  final int places;

  /// The exact number can be more than [above], and up to [max].
  final double above;
  final double max;

  @override
  State<SpinWheel> createState() => _SpinWheelState();
}

class _SpinWheelState extends State<SpinWheel> with _WheelState<SpinWheel> {
  @override
  List<double> get wantedSteps => widget.steps;
  @override
  double get value => widget.value;
  @override
  ValueChanged<double> get onChanged => widget.onChanged;
  @override
  Offset along(double by) => Offset(0, by > 0 ? 280 : -480);

  @override
  void initState() {
    super.initState();
    setUpWheel();
  }

  @override
  void didUpdateWidget(SpinWheel old) {
    super.didUpdateWidget(old);
    followValue();
  }

  @override
  void dispose() {
    tidyWheel();
    super.dispose();
  }

  String _words(double v) => widget.places > 0
      ? v.toStringAsFixed(
          (v * 10).roundToDouble() == v * 10 ? widget.places : 2,
        )
      : wheelNumber(v);

  Future<void> _exact() async {
    final exact = await askExact(
      context,
      unit: widget.unit,
      value: widget.value,
      above: widget.above,
      max: widget.max,
    );
    if (exact != null && mounted) widget.onChanged(exact);
  }

  @override
  Widget build(BuildContext context) {
    final small = MediaQuery.sizeOf(context).height < 700;
    final height = small ? 200.0 : 252.0;
    final at = indexOf(widget.value);
    return Semantics(
      container: true,
      slider: true,
      label: widget.unit,
      value: '${_words(widget.value)} ${widget.unit}',
      increasedValue: at + 1 < steps.length ? _words(steps[at + 1]) : null,
      decreasedValue: at > 0 ? _words(steps[at - 1]) : null,
      onIncrease: at + 1 < steps.length ? () => go(at + 1) : null,
      onDecrease: at > 0 ? () => go(at - 1) : null,
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(28)),
          child: ColoredBox(
            color: AuraColors.ice,
            child: SizedBox(
              height: height,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Positioned(
                    left: 7,
                    right: 7,
                    height: 76,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AuraColors.volt,
                        borderRadius: BorderRadius.all(Radius.circular(28)),
                      ),
                    ),
                  ),
                  ListWheelScrollView.useDelegate(
                    controller: wheel,
                    itemExtent: 54,
                    diameterRatio: 100,
                    perspective: 0.0001,
                    physics: const FixedExtentScrollPhysics(),
                    onSelectedItemChanged: picked,
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: steps.length,
                      builder: (context, i) => _Tick(
                        words: _words(steps[i]),
                        unit: widget.unit,
                        on: i == at,
                        onTap: i == at ? _exact : () => go(i),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tick extends StatelessWidget {
  const _Tick({
    required this.words,
    required this.unit,
    required this.on,
    required this.onTap,
  });

  final String words;
  final String unit;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedDefaultTextStyle(
              duration: motionOff(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              curve: AuraCurves.out,
              style: AuraType.tall(
                on ? 40 : 24,
                color: on ? AuraColors.white : AuraColors.soft,
                height: 1,
              ),
              child: Text(words, maxLines: 1),
            ),
            if (on) ...[
              const SizedBox(width: 7),
              Text(
                unit,
                style: AuraType.body(16, height: 1, color: AuraColors.white),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// A strip of numbers to swipe, with the picked one in a blue square.
class NumberStrip extends StatefulWidget {
  const NumberStrip({
    super.key,
    required this.steps,
    required this.value,
    required this.unit,
    required this.onChanged,
  });

  final List<double> steps;
  final double value;
  final String unit;
  final ValueChanged<double> onChanged;

  @override
  State<NumberStrip> createState() => _NumberStripState();
}

class _NumberStripState extends State<NumberStrip>
    with _WheelState<NumberStrip> {
  @override
  List<double> get wantedSteps => widget.steps;
  @override
  double get value => widget.value;
  @override
  ValueChanged<double> get onChanged => widget.onChanged;
  @override
  Offset along(double by) => Offset(by > 0 ? 300 : -300, 0);

  @override
  void initState() {
    super.initState();
    setUpWheel();
  }

  @override
  void didUpdateWidget(NumberStrip old) {
    super.didUpdateWidget(old);
    if (old.unit != widget.unit) steps = _with(value);
    followValue();
  }

  @override
  void dispose() {
    tidyWheel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final at = indexOf(widget.value);
    return Semantics(
      container: true,
      slider: true,
      label: 'Swipe left or right to choose ${widget.unit} amount',
      value: wheelNumber(widget.value),
      increasedValue: at + 1 < steps.length ? wheelNumber(steps[at + 1]) : null,
      decreasedValue: at > 0 ? wheelNumber(steps[at - 1]) : null,
      onIncrease: at + 1 < steps.length ? () => go(at + 1) : null,
      onDecrease: at > 0 ? () => go(at - 1) : null,
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(26)),
          child: ColoredBox(
            color: AuraColors.ice,
            child: SizedBox(
              height: 84,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const SizedBox(
                    width: 92,
                    height: 84,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AuraColors.volt,
                        borderRadius: BorderRadius.all(Radius.circular(28)),
                      ),
                    ),
                  ),
                  RotatedBox(
                    quarterTurns: -1,
                    child: ListWheelScrollView.useDelegate(
                      controller: wheel,
                      itemExtent: 88,
                      diameterRatio: 100,
                      perspective: 0.0001,
                      physics: const FixedExtentScrollPhysics(),
                      onSelectedItemChanged: picked,
                      childDelegate: ListWheelChildBuilderDelegate(
                        childCount: steps.length,
                        builder: (context, i) => RotatedBox(
                          quarterTurns: 1,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => go(i),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: AnimatedDefaultTextStyle(
                                    duration: motionOff(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 180),
                                    curve: AuraCurves.out,
                                    style: AuraType.tall(
                                      i == at ? 40 : 28,
                                      height: 1,
                                      color: i == at
                                          ? AuraColors.white
                                          : AuraColors.soft,
                                    ),
                                    child: Text(
                                      wheelNumber(steps[i]),
                                      maxLines: 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
