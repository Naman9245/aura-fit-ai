import 'package:aurafit/buddies/gaze.dart';
import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/features/onboarding/onboarding_controller.dart';
import 'package:aurafit/features/story/story_words.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/height.dart';
import 'package:aurafit/services/targets.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/choice_card.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What each question asks, why, and what Josh says over it.
extension QuestionWords on OnboardingStep {
  String get title => switch (this) {
    OnboardingStep.goal => 'What’s your main goal?',
    OnboardingStep.birthDate => 'When were you born?',
    OnboardingStep.sex => 'What’s your sex?',
    OnboardingStep.body => 'Your height and weight',
    OnboardingStep.activity => 'How active is a normal week?',
    OnboardingStep.diet => 'What do you eat?',
  };

  String get why => switch (this) {
    OnboardingStep.goal =>
      'Your daily targets are built around it. You can change it later.',
    OnboardingStep.birthDate =>
      'Your age changes how much energy your body uses. AURA is for adults, '
          '$minAge and over.',
    OnboardingStep.sex =>
      'Only the calorie formula uses this: bodies of the same size use a '
          'little more energy if male.',
    OnboardingStep.body =>
      'Your weight sets your protein and water as well as calories.',
    OnboardingStep.activity => 'Count exercise and how much you move at work.',
    OnboardingStep.diet => 'So food suggestions fit your diet.',
  };

  String get says => switch (this) {
    OnboardingStep.goal => 'What’s the goal?',
    OnboardingStep.birthDate => 'When’s the big day?',
    OnboardingStep.sex => 'Just for the maths!',
    OnboardingStep.body => 'Stand up tall!',
    OnboardingStep.activity => 'Be honest!',
    OnboardingStep.diet => 'Now, the food!',
  };

  /// Answered with the number keys.
  bool get hasKeys =>
      this == OnboardingStep.birthDate || this == OnboardingStep.body;
}

/// One question and its answers, on the page Josh is holding.
class StoryQuestion extends ConsumerWidget {
  const StoryQuestion({
    super.key,
    required this.step,
    required this.forward,
    required this.compact,
    required this.onPicked,
    required this.onNext,
    required this.onSkip,
    required this.onKey,
    required this.onLook,
  });

  final OnboardingStep step;

  /// Which way it comes in: from the right, or going back, from the left.
  final bool forward;

  /// Tighter, for short screens.
  final bool compact;

  /// An answer was tapped: the next question comes by itself.
  final VoidCallback onPicked;

  /// Continue was tapped, under the number keys.
  final VoidCallback onNext;
  final VoidCallback onSkip;

  /// A number key was tapped.
  final VoidCallback onKey;

  /// What he says about the box that's being filled in, and whether he
  /// shuts his eyes for it.
  final void Function(String says, {required bool shy}) onLook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(onboardingProvider);
    final answers = ref.read(onboardingProvider.notifier);
    var n = 0;
    // Everything on the page slides in, one after another.
    Widget slide(Widget child) => _SlideIn(
      wait: Duration(milliseconds: 40 + 34 * n++),
      forward: forward,
      child: child,
    );
    List<Widget> choices<T>(
      List<(T, String, String?)> options,
      bool Function(T) isPicked,
      ValueChanged<T> onPick,
    ) => [
      for (final (value, label, line) in options) ...[
        SizedBox(height: compact ? 6 : 8),
        slide(
          Builder(
            builder: (context) => ChoiceCard(
              title: label,
              subtitle: line,
              selected: isPicked(value),
              dimmed: options.any((o) => isPicked(o.$1)),
              onTap: () {
                HapticFeedback.selectionClick().ignore();
                Gaze.now.lookAtWidget(context, hold: 0.52);
                onPick(value);
                onPicked();
              },
            ),
          ),
        ),
      ],
    ];

    // Over the number keys on a small phone, the title keeps to one line.
    var titleSize = compact ? 20.0 : 22.0;
    if (compact && step.hasKeys) {
      final fits = AuraType.fit(
        step.title,
        AuraType.wide,
        width: MediaQuery.sizeOf(context).width - 42,
        max: titleSize,
      );
      if (fits > 14.5) titleSize = fits;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        slide(
          Semantics(
            header: true,
            child: Text(
              step.title,
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: compact ? 1 : 1.15),
              style: AuraType.wide(titleSize, color: AuraColors.ink),
            ),
          ),
        ),
        const SizedBox(height: 6),
        slide(
          Text(
            step.why,
            style: AuraType.body(
              compact ? 14.5 : 16,
              height: compact ? 1.3 : 1.4,
              color: AuraColors.soft,
            ),
          ),
        ),
        SizedBox(height: compact ? 4 : 7),
        ...switch (step) {
          OnboardingStep.goal => choices<GoalType>(
            [for (final g in GoalType.values) (g, g.label, null)],
            (g) => draft.goal == g,
            answers.chooseGoal,
          ),
          OnboardingStep.sex => choices<Sex?>(
            [
              for (final s in Sex.values) (s, s.label, null),
              (
                null,
                'I’d rather not say',
                'We’ll use the middle of the two, and the higher safe '
                    'minimum.',
              ),
            ],
            (s) => draft.sexAnswered && draft.sex == s,
            answers.chooseSex,
          ),
          OnboardingStep.activity => choices<ActivityLevel>(
            [
              for (final a in ActivityLevel.values)
                (a, a.label, '${a.description}.'),
            ],
            (a) => draft.activity == a,
            answers.chooseActivity,
          ),
          OnboardingStep.diet => [
            ...choices<DietType>(
              [for (final d in DietType.values) (d, d.label, null)],
              (d) => draft.diet == d,
              answers.chooseDiet,
            ),
            slide(
              TextButton(onPressed: onSkip, child: const Text('Skip this one')),
            ),
          ],
          OnboardingStep.birthDate => [
            slide(_BirthPad(compact: compact, onNext: onNext, onKey: onKey)),
          ],
          OnboardingStep.body => [
            slide(
              _BodyPad(
                compact: compact,
                onNext: onNext,
                onKey: onKey,
                onLook: onLook,
              ),
            ),
          ],
        },
      ],
    );
  }
}

class _SlideIn extends StatelessWidget {
  const _SlideIn({
    required this.child,
    required this.wait,
    required this.forward,
  });

  final Widget child;
  final Duration wait;
  final bool forward;

  @override
  Widget build(BuildContext context) => Once(
    length: const Duration(milliseconds: 360),
    wait: wait,
    builder: (context, t, child) {
      final e = AuraCurves.out.transform(t);
      final way = forward ? 1.0 : -1.0;
      return Opacity(
        opacity: (e / 0.62).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(
            way * through(e, const [(0, 60), (0.62, -6), (1, 0)]),
            0,
          ),
          child: Transform.scale(
            scale: through(e, const [(0, 0.94), (0.62, 1), (1, 1)]),
            child: child,
          ),
        ),
      );
    },
    child: child,
  );
}

// ---- numbers, with their own keys ----

/// A box that takes a number.
class _Field {
  const _Field(
    this.name, {
    required this.most,
    required this.example,
    this.unit,
    this.point = false,
    this.zero = false,
    this.flex = 1,
  });

  final String name;

  /// How many digits it takes.
  final int most;

  /// Shown pale until something's typed.
  final String example;
  final String? unit;

  /// Takes a decimal point.
  final bool point;

  /// May start with a nought, like 05 for May.
  final bool zero;
  final int flex;
}

/// Boxes to fill in, a line about what's in them, Continue, and the keys.
class _NumberPad extends StatelessWidget {
  const _NumberPad({
    required this.fields,
    required this.values,
    required this.at,
    required this.big,
    required this.compact,
    required this.line,
    required this.good,
    required this.onFocus,
    required this.onKey,
    required this.onDelete,
    required this.onNext,
    this.aside,
  });

  final List<_Field> fields;
  final List<String> values;
  final int at;
  final bool big;
  final bool compact;

  /// What's wrong, or what it comes to.
  final String line;

  /// The numbers make sense: Continue is ready.
  final bool good;
  final ValueChanged<int> onFocus;
  final ValueChanged<String> onKey;
  final VoidCallback onDelete;
  final VoidCallback onNext;

  /// At the end of [line].
  final Widget? aside;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final keyHeight = (screen.height * 0.056).clamp(34.0, 50.0);
    Widget key(String label, Widget child, VoidCallback? onTap) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(3.5),
        child: onTap == null
            ? SizedBox(height: keyHeight)
            : Pressable(
                child: Builder(
                  builder: (context) {
                    void press() {
                      HapticFeedback.selectionClick().ignore();
                      Gaze.now.lookAtWidget(context, hold: 0.9);
                      onTap();
                    }

                    return Semantics(
                      button: true,
                      label: label,
                      onTap: press,
                      excludeSemantics: true,
                      child: Material(
                        color: AuraColors.white,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(14),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: press,
                          child: SizedBox(
                            height: keyHeight,
                            child: Center(child: child),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
    Widget digit(String d) => key(
      d,
      Text(
        d,
        textScaler: TextScaler.noScaling,
        style: AuraType.body(
          20,
          weight: FontWeight.w500,
          height: 1,
          color: AuraColors.ink,
        ),
      ),
      () => onKey(d),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: compact ? 5 : 7),
        Row(
          children: [
            for (final (i, field) in fields.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                flex: field.flex,
                child: _Box(
                  field: field,
                  value: values[i],
                  on: i == at,
                  size: compact
                      ? (big ? 42 : 34)
                      : (big && fields.length < 3 ? 60 : 46),
                  height: compact ? 66 : 88,
                  onTap: () => onFocus(i),
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: compact ? 4 : 8),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Row(
            children: [
              if (good) ...[
                const AuraIcon(AuraIcons.check, size: 20),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    line,
                    style: AuraType.body(
                      14.5,
                      weight: FontWeight.w600,
                      height: 1.25,
                      color: AuraColors.ink,
                    ),
                  ),
                ),
              ),
              ?aside,
            ],
          ),
        ),
        SizedBox(height: compact ? 4 : 8),
        AuraKey(
          'Continue',
          small: compact,
          fill: true,
          onPressed: good ? onNext : null,
        ),
        const SizedBox(height: 12),
        // The keys go out to the page's edges, and on under its foot.
        LayoutBuilder(
          builder: (context, box) => SizedBox(
            height: (keyHeight + 7) * 4 + 12,
            child: OverflowBox(
              minWidth: box.maxWidth + 40,
              maxWidth: box.maxWidth + 40,
              minHeight: 0,
              maxHeight: double.infinity,
              alignment: Alignment.topCenter,
              child: ColoredBox(
                color: AuraColors.mist,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(5.5, 6, 5.5, 160),
                  child: Column(
                    children: [
                      for (final row in const ['123', '456', '789'])
                        Row(
                          children: [for (final d in row.split('')) digit(d)],
                        ),
                      Row(
                        children: [
                          key(
                            'Point',
                            Text(
                              '.',
                              textScaler: TextScaler.noScaling,
                              style: AuraType.body(
                                22,
                                weight: FontWeight.w700,
                                height: 1,
                                color: AuraColors.ink,
                              ),
                            ),
                            fields[at].point ? () => onKey('.') : null,
                          ),
                          digit('0'),
                          key(
                            'Delete',
                            const AuraIcon(
                              AuraIcons.left,
                              size: 22,
                              color: AuraColors.ink,
                            ),
                            onDelete,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.field,
    required this.value,
    required this.on,
    required this.size,
    required this.height,
    required this.onTap,
  });

  final _Field field;
  final String value;
  final bool on;
  final double size;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    void press() {
      Gaze.now.lookAtWidget(context, hold: 0.7);
      onTap();
    }

    return Semantics(
      button: true,
      selected: on,
      label: '${field.name}, ${value.isEmpty ? 'empty' : value}',
      onTap: press,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: press,
        child: AnimatedContainer(
          duration: motionOff(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          height: height,
          padding: const EdgeInsets.fromLTRB(13, 9, 10, 8),
          decoration: BoxDecoration(
            color: on ? AuraColors.white : AuraColors.ice,
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            border: Border.all(
              color: on ? AuraColors.volt : AuraColors.ice,
              width: 2.5,
            ),
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  field.name,
                  style: AuraType.body(
                    14,
                    height: 1.15,
                    color: AuraColors.soft,
                  ),
                ),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.bottomLeft,
                          child: Row(
                            children: [
                              Text(
                                value.isEmpty ? field.example : value,
                                style: AuraType.tall(
                                  size,
                                  height: 0.9,
                                  color: value.isEmpty
                                      ? AuraColors.mist
                                      : AuraColors.ink,
                                ),
                              ),
                              if (on)
                                Container(
                                  margin: const EdgeInsets.only(left: 4),
                                  width: 2.5,
                                  height: size * 0.72,
                                  color: AuraColors.volt,
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (field.unit != null)
                        Text(
                          field.unit!,
                          style: AuraType.body(
                            14,
                            height: 1.2,
                            color: AuraColors.soft,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Typing into one of several boxes: the first key in a box replaces what
/// was there.
mixin _Typing<T extends StatefulWidget> on State<T> {
  List<_Field> get fields;
  late List<String> values;
  int at = 0;
  bool _fresh = true;

  /// The keys moved on to this box by themselves. From one that was tapped,
  /// to change it, they don't move on over what's already filled in.
  bool _moved = true;

  /// The values changed.
  void changed();

  /// Moves on by itself once the box can't take more.
  bool full(int at, String value) => value.length >= fields[at].most;

  void focus(int i, {bool moved = false}) {
    setState(() {
      at = i;
      _fresh = true;
      _moved = moved;
    });
  }

  void typed(String key) {
    // A point just after moving on belongs to the number before: 172, .5.
    if (key == '.' && _fresh && _moved && at > 0 && fields[at - 1].point) {
      final before = values[at - 1];
      if (before.isNotEmpty && !before.contains('.')) {
        focus(at - 1);
        _fresh = false;
      }
    }
    var value = _fresh ? '' : values[at];
    if (key == '.' && (value.isEmpty || value.contains('.'))) return;
    if (key == '0' && value.isEmpty && !fields[at].zero) return;
    // One digit after the point.
    final point = value.indexOf('.');
    if (point >= 0 && value.length - point > 1) return;
    if (value.replaceAll('.', '').length >= fields[at].most && key != '.') {
      return;
    }
    value += key;
    _fresh = false;
    setState(() => values[at] = value);
    changed();
    if (key == '.' || at == fields.length - 1 || !full(at, value)) return;
    if (_moved || values[at + 1].isEmpty) focus(at + 1, moved: true);
  }

  void deleted() {
    final value = values[at];
    if (value.isEmpty) {
      // Back into the box before, like a phone number.
      if (at > 0) focus(at - 1);
      _fresh = false;
      return;
    }
    _fresh = false;
    setState(() => values[at] = value.substring(0, value.length - 1));
    changed();
  }
}

class _BirthPad extends ConsumerStatefulWidget {
  const _BirthPad({
    required this.compact,
    required this.onNext,
    required this.onKey,
  });

  final bool compact;
  final VoidCallback onNext;
  final VoidCallback onKey;

  @override
  ConsumerState<_BirthPad> createState() => _BirthPadState();
}

class _BirthPadState extends ConsumerState<_BirthPad> with _Typing<_BirthPad> {
  @override
  final fields = const [
    _Field('Day', most: 2, example: '10', zero: true, flex: 10),
    _Field('Month', most: 2, example: '5', zero: true, flex: 10),
    _Field('Year', most: 4, example: '1996', flex: 13),
  ];

  String? _problem;

  @override
  void initState() {
    super.initState();
    final date = ref.read(onboardingProvider).birthDate;
    values = date == null
        ? ['', '', '']
        : ['${date.day}', '${date.month}', '${date.year}'];
  }

  // A day over 3 or a month over 1 can't have a second digit.
  @override
  bool full(int at, String value) =>
      super.full(at, value) ||
      (at == 0 && int.parse(value) > 3) ||
      (at == 1 && int.parse(value) > 1);

  @override
  void changed() {
    final [day, month, year] = [for (final v in values) int.tryParse(v)];
    final answers = ref.read(onboardingProvider.notifier);
    if (day == null || month == null || year == null || values[2].length < 4) {
      answers.setBirthDate(null);
      setState(() => _problem = null);
      return;
    }
    final date = DateTime(year, month, day);
    final real = date.year == year && date.month == month && date.day == day;
    final problem = real ? birthDateProblem(date) : 'That date doesn’t exist.';
    answers.setBirthDate(problem == null ? date : null);
    setState(() => _problem = problem);
  }

  @override
  Widget build(BuildContext context) {
    final date = ref.watch(onboardingProvider.select((d) => d.birthDate));
    final now = clock.now();
    return _NumberPad(
      fields: fields,
      values: values,
      at: at,
      big: false,
      compact: widget.compact,
      line:
          _problem ??
          (date == null
              ? 'Type the day, month and year.'
              : '${formatDate(date)}: you’re '
                    '${ageOn(date, DateTime(now.year, now.month, now.day))}.'),
      good: date != null,
      onFocus: focus,
      onKey: (key) {
        widget.onKey();
        typed(key);
      },
      onDelete: () {
        widget.onKey();
        deleted();
      },
      onNext: widget.onNext,
    );
  }
}

class _BodyPad extends ConsumerStatefulWidget {
  const _BodyPad({
    required this.compact,
    required this.onNext,
    required this.onKey,
    required this.onLook,
  });

  final bool compact;
  final VoidCallback onNext;
  final VoidCallback onKey;
  final void Function(String says, {required bool shy}) onLook;

  @override
  ConsumerState<_BodyPad> createState() => _BodyPadState();
}

class _BodyPadState extends ConsumerState<_BodyPad> with _Typing<_BodyPad> {
  HeightUnit _unit = HeightUnit.cm;

  static const _weight = _Field(
    'Weight',
    most: 4,
    example: '65',
    unit: 'kg',
    point: true,
    flex: 12,
  );

  @override
  List<_Field> get fields => switch (_unit) {
    HeightUnit.cm => const [
      _Field('Height', most: 4, example: '170', unit: 'cm', point: true),
      _Field('Weight', most: 4, example: '65', unit: 'kg', point: true),
    ],
    HeightUnit.feetInches => const [
      _Field('Feet', most: 1, example: '5', unit: 'ft', flex: 10),
      _Field('Inches', most: 2, example: '7', unit: 'in', zero: true, flex: 10),
      _weight,
    ],
  };

  @override
  void initState() {
    super.initState();
    final draft = ref.read(onboardingProvider);
    values = [_show(draft.heightCm), _show(draft.weightKg)];
  }

  static String _show(double? x) =>
      x == null ? '' : formatDecimal(x, places: 1);

  // 60 to 250 kg and 120 to 230 cm: three digits, or a point.
  @override
  bool full(int at, String value) => switch (_unit) {
    HeightUnit.cm => at == 0 && value.length == 3 && !value.contains('.'),
    HeightUnit.feetInches =>
      at == 0 || (at == 1 && (value.length == 2 || int.parse(value) > 1)),
  };

  @override
  void focus(int i, {bool moved = false}) {
    super.focus(i, moved: moved);
    final weight = i == fields.length - 1;
    widget.onLook(weight ? 'I’m not looking!' : 'Stand up tall!', shy: weight);
  }

  double? get _typedCm {
    if (_unit == HeightUnit.cm) return double.tryParse(values[0]);
    final feet = int.tryParse(values[0]);
    final inches = values[1].isEmpty ? 0 : int.tryParse(values[1]);
    if (feet == null || inches == null || inches > 11) return null;
    return cmFromFeetInches(feet, inches.toDouble());
  }

  @override
  void changed() {
    final cm = _typedCm;
    final kg = double.tryParse(values.last);
    ref.read(onboardingProvider.notifier)
      ..setHeight(
        cm != null && cm >= minHeightCm && cm <= maxHeightCm ? cm : null,
      )
      ..setWeight(
        kg != null && kg >= minWeightKg && kg <= maxWeightKg ? kg : null,
      );
  }

  void _switch() {
    // A height already given carries across, so switching never loses it.
    final cm = ref.read(onboardingProvider).heightCm;
    final weight = values.last;
    setState(() {
      if (_unit == HeightUnit.cm) {
        final f = cm == null ? null : feetInchesFromCm(cm);
        _unit = HeightUnit.feetInches;
        values = ['${f?.feet ?? ''}', '${f?.inches ?? ''}', weight];
      } else {
        _unit = HeightUnit.cm;
        values = [_show(cm), weight];
      }
    });
    focus(0, moved: true);
  }

  String get _line {
    final draft = ref.read(onboardingProvider);
    final cm = draft.heightCm;
    final kg = draft.weightKg;
    final tall = values.first.isNotEmpty;
    if (cm == null && tall && (values.first.length > 2 || _tooShort)) {
      if (_unit == HeightUnit.cm) {
        return 'Height is between ${minHeightCm.round()} and '
            '${maxHeightCm.round()} cm.';
      }
      if ((int.tryParse(values[1]) ?? 0) > 11) return 'Inches go up to 11.';
      final low = feetInchesFromCm(minHeightCm);
      final high = feetInchesFromCm(maxHeightCm);
      return 'Between ${low.feet} ft ${low.inches} in and '
          '${high.feet} ft ${high.inches} in.';
    }
    if (kg == null && values.last.length > 1) {
      return 'Weight is between ${minWeightKg.round()} and '
          '${maxWeightKg.round()} kg.';
    }
    if (cm == null) return 'Type your height.';
    final f = feetInchesFromCm(cm);
    final height = _unit == HeightUnit.cm
        ? '${f.feet} ft ${f.inches} in'
        : '${formatDecimal(cm, places: 1)} cm';
    if (kg == null) return '$height. Now your weight.';
    return '$height, ${(kg * 2.2046).round()} lb';
  }

  bool get _tooShort =>
      _unit == HeightUnit.feetInches &&
      (values[1].isNotEmpty || (int.tryParse(values[0]) ?? 0) > 7);

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(onboardingProvider);
    return _NumberPad(
      fields: fields,
      values: values,
      at: at,
      big: true,
      compact: widget.compact,
      line: _line,
      good: draft.heightCm != null && draft.weightKg != null,
      onFocus: focus,
      onKey: (key) {
        widget.onKey();
        typed(key);
      },
      onDelete: () {
        widget.onKey();
        deleted();
      },
      onNext: widget.onNext,
      aside: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 32),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: AuraType.body(14.5, weight: FontWeight.w600, height: 1.25),
        ),
        onPressed: _switch,
        child: Text(_unit == HeightUnit.cm ? 'Use feet' : 'Use cm'),
      ),
    );
  }
}
