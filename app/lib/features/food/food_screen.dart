import 'package:aurafit/buddies/gaze.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stages.dart';
import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/account/account_sheet.dart';
import 'package:aurafit/features/nutrition/log_meal_screen.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/meal_text_parser.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/diary_state.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/portion_wheel_picker.dart';
import 'package:aurafit/widgets/speak_button.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Logging food (PRD N1, N2, N3, N11, N12): Josh holds the box where you
/// type or say a meal for AI to read, then the food list, saved meals and
/// quick add, the last few dishes in one tap, and the day's meals to edit,
/// repeat or save.
class FoodScreen extends ConsumerStatefulWidget {
  const FoodScreen({super.key});

  @override
  ConsumerState<FoodScreen> createState() => _FoodScreenState();
}

class _FoodScreenState extends ConsumerState<FoodScreen> {
  final _typed = TextEditingController();

  /// The meal new food goes to. Until one is picked, it follows the clock.
  Meal? _picked;

  Meal get _meal => _picked ?? defaultMealForHour(clock.now().hour);

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _open(DateTime day, LogMealMode mode) async {
    final typed = _typed.text.trim();
    final reading = mode == LogMealMode.text && typed.isNotEmpty;
    final saved = await openMealLogger(
      context,
      LogMealArgs(
        day: day,
        meal: _meal,
        mode: mode,
        initialQuery: reading ? typed : '',
        readNow: reading,
      ),
    );
    if (saved && reading) _typed.clear();
  }

  Future<void> _logAgain(
    BuildContext chip,
    DateTime day,
    MealEntryRow recent,
  ) async {
    StageHand.feed(chip);
    final undo = await ref
        .read(logRepositoryProvider)
        .logEntry(
          NewMealEntry(
            foodId: recent.foodId,
            name: recent.name,
            meal: _meal,
            day: day,
            portionUnit: recent.portionUnit,
            portionCount: recent.portionCount,
            oilLevel: recent.oilLevel,
            grams: recent.grams,
            kcal: recent.kcal,
            proteinG: recent.proteinG,
            carbsG: recent.carbsG,
            fatG: recent.fatG,
            source: EntrySource.repeat,
          ),
        );
    if (mounted) showUndo(context, undo);
  }

  @override
  Widget build(BuildContext context) {
    final yesterday = ref.watch(viewingYesterdayProvider);
    final day = ref.watch(viewedDayProvider);
    final read = ref.watch(daySummaryProvider(day));
    final summary = read.value;
    void readAgain() => ref.invalidate(daySummaryProvider(day));
    final entries = summary?.entries ?? const <MealEntryRow>[];
    final recents = ref.watch(recentFoodsProvider).value ?? const [];
    final foods = ref.watch(foodsByIdProvider).value?.length;
    final who = ref.watch(whoProvider);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 28,
        ),
        children: [
          TabTop(
            small: formatDay(day),
            title: 'FOOD',
            actions: const [AccountButton()],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: DaySwitch(isToday: !yesterday),
            ),
          ),
          _Asker(
            who: who,
            meal: _meal,
            onMeal: (meal) {
              HapticFeedback.selectionClick().ignore();
              setState(() => _picked = meal);
            },
            controller: _typed,
            onRead: () => _open(day, LogMealMode.text),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: staggered(gap: 22, [
                Column(
                  children: [
                    _SearchPill(
                      foods: foods,
                      onTap: () => _open(day, LogMealMode.search),
                    ),
                    const SizedBox(height: 8),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _Way(
                              icon: AuraIcons.bookmark,
                              title: 'Saved meals',
                              line: 'Your usual plate in one tap',
                              onTap: () => _open(day, LogMealMode.saved),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _Way(
                              icon: AuraIcons.keypad,
                              title: 'Quick add',
                              line: 'Just the calories, from a label',
                              onTap: () => _open(day, LogMealMode.manual),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (recents.isNotEmpty)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Again, in one tap',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      // Past the page's own margins, to the screen's edges.
                      SizedBox(
                        height: ChipRow.heightOf(context),
                        child: OverflowBox(
                          maxWidth: MediaQuery.sizeOf(context).width,
                          child: ChipRow(
                            children: [
                              for (final item in recents)
                                Builder(
                                  builder: (chip) => Tooltip(
                                    message:
                                        'Add ${item.name} to ${_meal.label}',
                                    child: AuraChip(
                                      item.name,
                                      icon: AuraIcons.plus,
                                      onTap: () => _logAgain(chip, day, item),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHead(
                      yesterday ? 'Eaten yesterday' : 'Eaten today',
                      trailing: summary == null
                          ? null
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                CountUp(
                                  value: entries.fold<double>(
                                    0,
                                    (s, e) => s + e.kcal,
                                  ),
                                  fromZero: false,
                                  format: (v) => formatWhole(v.round()),
                                  style: AuraType.tall(
                                    32,
                                    color: AuraColors.volt,
                                    height: 1,
                                  ),
                                ),
                                const Text(' kcal'),
                              ],
                            ),
                    ),
                    const SizedBox(height: 2),
                    if (summary == null) ...[
                      const SizedBox(height: 8),
                      DiaryMissing(failed: read.hasError, onRetry: readAgain),
                    ] else if (read.hasError)
                      DiaryStale(readAt: summary.readAt, onRetry: readAgain),
                    if (summary != null)
                      for (final meal in Meal.inDayOrder) ...[
                        const SizedBox(height: 8),
                        _MealSectionCard(
                          meal: meal,
                          day: day,
                          entries: summary.entriesFor(meal),
                          onAdd: () => openMealLogger(
                            context,
                            LogMealArgs(day: day, meal: meal),
                          ),
                        ),
                      ],
                  ],
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// Josh looks over a box that asks what you ate: type it or say it, and AI
/// reads it; the food list supplies the numbers wherever a dish matches
/// (PRD N2, N8). His eyes follow the words as you type.
class _Asker extends StatefulWidget {
  const _Asker({
    required this.who,
    required this.meal,
    required this.onMeal,
    required this.controller,
    required this.onRead,
  });

  final Who who;
  final Meal meal;
  final ValueChanged<Meal> onMeal;
  final TextEditingController controller;
  final VoidCallback onRead;

  @override
  State<_Asker> createState() => _AskerState();
}

class _AskerState extends State<_Asker> {
  static const _ledge = 122.0;

  final _focus = FocusNode();
  final _field = GlobalKey();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_read);
    widget.controller.addListener(_read);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_read);
    _focus.dispose();
    super.dispose();
  }

  // He reads along: about where the last letter is.
  void _read() {
    if (!_focus.hasFocus) return;
    final box = _field.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final x = 20.0 + widget.controller.text.length * 9;
    Gaze.now.lookAt(
      box.localToGlobal(Offset(x.clamp(20.0, box.size.width - 60), 26)),
      hold: 2.6,
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 11),
    child: Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: _ledge),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AuraColors.white,
              borderRadius: const BorderRadius.all(Radius.circular(36)),
              border: Border.all(color: AuraColors.ice, width: 1.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x290628FD),
                  offset: Offset(0, 14),
                  blurRadius: 40,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 30, 0, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ChipRow(
                    inset: 17,
                    children: [
                      for (final option in Meal.inDayOrder)
                        AuraChip(
                          option.label,
                          selected: option == widget.meal,
                          onTap: () => widget.onMeal(option),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(17, 12, 17, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHead('What did you eat?', size: 21.5),
                        Text(
                          'Type it any way you like, or just say it.',
                          style: AuraType.body(16, color: AuraColors.soft),
                        ),
                        const SizedBox(height: 14),
                        Stack(
                          key: _field,
                          children: [
                            TextField(
                              controller: widget.controller,
                              focusNode: _focus,
                              minLines: 3,
                              maxLines: 4,
                              maxLength: maxMealTextLength,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => widget.onRead(),
                              style: AuraType.body(17, color: AuraColors.ink),
                              decoration: InputDecoration(
                                hintText: '2 toast, 1 bowl of chilli, salad',
                                hintMaxLines: 5,
                                hintStyle: AuraType.body(
                                  17,
                                  color: AuraColors.hint,
                                ),
                                counterText: '',
                                contentPadding: const EdgeInsets.fromLTRB(
                                  16,
                                  14,
                                  62,
                                  14,
                                ),
                              ),
                            ),
                            Positioned(
                              right: 10,
                              bottom: 10,
                              child: SpeakButton(
                                controller: widget.controller,
                                onHeard: widget.onRead,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        AuraKey(
                          'Read it',
                          icon: AuraIcons.spark,
                          onPressed: widget.onRead,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: _ledge,
          child: BuddyHost(
            who: widget.who,
            stage: (who) => LedgeStage(who, ppm: who == Who.josh ? 168 : 160),
            at: 0.3,
            keepSpeechInside: true,
            says: widget.who == Who.josh
                ? 'I’m all ears!'
                : 'What was for ${widget.meal.label.toLowerCase()}?',
          ),
        ),
      ],
    ),
  );
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.foods, required this.onTap});

  /// How many foods there are to search, once they're counted.
  final int? foods;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AuraCard(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    onTap: onTap,
    child: Row(
      children: [
        const AuraIcon(AuraIcons.search, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            foods == null ? 'Search foods' : 'Search $foods foods',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ],
    ),
  );
}

class _Way extends StatelessWidget {
  const _Way({
    required this.icon,
    required this.title,
    required this.line,
    required this.onTap,
  });

  final AuraIcons icon;
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AuraCard(
    padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AuraIcon(icon),
        const SizedBox(height: 9),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        Text(
          line,
          style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
        ),
      ],
    ),
  );
}

/// One meal of the day: what's in it to edit or delete, yesterday's in one
/// tap when it's empty, and saving it as a favourite (PRD N3, N11).
class _MealSectionCard extends ConsumerWidget {
  const _MealSectionCard({
    required this.meal,
    required this.day,
    required this.entries,
    required this.onAdd,
  });

  final Meal meal;
  final DateTime day;
  final List<MealEntryRow> entries;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final mealKcal = entries.fold<double>(0, (s, e) => s + e.kcal).round();
    final mealProtein = entries.fold<double>(0, (s, e) => s + e.proteinG);
    final prevDay = DateTime(day.year, day.month, day.day - 1);
    final prevEntries = entries.isEmpty
        ? (ref.watch(daySummaryProvider(prevDay)).value?.entriesFor(meal) ??
              const <MealEntryRow>[])
        : const <MealEntryRow>[];
    final name = meal.label.toLowerCase();

    return AuraCard(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(meal.label, style: text.titleMedium),
                    Text(
                      entries.isEmpty
                          ? 'Nothing yet'
                          : '${formatWhole(mealKcal)} kcal · '
                                '${formatDecimal(mealProtein, places: 1)} g '
                                'protein',
                      style: text.bodyMedium?.copyWith(color: AuraColors.soft),
                    ),
                  ],
                ),
              ),
              if (entries.isNotEmpty)
                IconButton(
                  tooltip: 'Save $name as favourite',
                  icon: const AuraIcon(AuraIcons.bookmark, size: 22),
                  onPressed: () => _saveMealDialog(context, ref),
                ),
              RoundKey(
                AuraIcons.plus,
                label: 'Add to $name',
                tone: KeyTone.white,
                onPressed: onAdd,
              ),
            ],
          ),
          if (prevEntries.isNotEmpty) ...[
            const SizedBox(height: 8),
            Builder(
              builder: (context) => AuraKey(
                'Repeat yesterday (${prevEntries.length} '
                '${prevEntries.length == 1 ? 'item' : 'items'} · '
                '${formatWhole(prevEntries.fold<double>(0, (s, e) => s + e.kcal).round())} kcal)',
                icon: AuraIcons.sync,
                tone: KeyTone.white,
                small: true,
                fill: true,
                onPressed: () async {
                  StageHand.feed(context);
                  final offerUndo = undoBar(context);
                  final undo = await ref
                      .read(logRepositoryProvider)
                      .repeatYesterdayMeal(day: day, meal: meal);
                  if (undo != null) offerUndo(undo);
                },
              ),
            ),
          ],
          for (final entry in entries)
            InkWell(
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              onTap: () async {
                final offerUndo = undoBar(context);
                final undo = await showEditMealEntrySheet(context, entry);
                if (undo != null) offerUndo(undo);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 6, 6, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.name,
                            style: AuraType.body(
                              16,
                              height: 1.3,
                              color: AuraColors.ink,
                            ),
                          ),
                          Text(
                            entrySubtitle(entry),
                            style: text.bodyMedium?.copyWith(
                              color: AuraColors.soft,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatWhole(entry.kcal.round()),
                      semanticsLabel: '${formatWhole(entry.kcal.round())} kcal',
                      style: AuraType.tall(
                        18,
                        color: AuraColors.ink,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _saveMealDialog(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final log = ref.read(logRepositoryProvider);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameMealDialog('My ${meal.label.toLowerCase()}'),
    );
    if (name == null) return;
    await log.saveMealTemplate(
      name: name,
      items: [
        for (final e in entries)
          SavedMealDraftItem(
            foodId: e.foodId,
            name: e.name,
            portionUnit: e.portionUnit,
            portionCount: e.portionCount,
            oilLevel: e.oilLevel,
            grams: e.grams,
            kcal: e.kcal,
            proteinG: e.proteinG,
            carbsG: e.carbsG,
            fatG: e.fatG,
          ),
      ],
    );
    messenger.showSnackBar(
      const SnackBar(content: Text('Saved to your meals.')),
    );
  }
}

/// Asks what to call a saved meal, and closes with the name.
class _NameMealDialog extends StatefulWidget {
  const _NameMealDialog(this.name);

  final String name;

  @override
  State<_NameMealDialog> createState() => _NameMealDialogState();
}

class _NameMealDialogState extends State<_NameMealDialog> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Save this meal'),
    content: TextField(
      controller: _name,
      autofocus: true,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _save(),
      decoration: const InputDecoration(labelText: 'Name, like Gym breakfast'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}

/// An entry's portion, oil, where its numbers came from, and its protein:
/// "2 pieces · Home style · 6.9 g protein".
String entrySubtitle(MealEntryRow e) {
  final parts = <String>[];
  if (e.portionUnit != null && e.portionCount != null) {
    parts.add(portionLabel(e.portionCount!, e.portionUnit!));
  } else {
    parts.add('${formatDecimal(e.grams, places: 0)} g');
  }
  if (e.oilLevel case final oil?) {
    parts.add(switch (oil) {
      OilLevel.low => 'Low oil',
      OilLevel.home => 'Home style',
      OilLevel.extra => 'Extra oil',
    });
  }
  if (e.source == EntrySource.text && e.foodId == null) {
    parts.add('AI estimate');
  }
  parts.add('${formatDecimal(e.proteinG, places: 1)} g protein');
  return parts.join(' · ');
}
