import 'dart:async';

import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/dish_builder.dart';
import 'package:aurafit/services/egg.dart';
import 'package:aurafit/services/food_families.dart';
import 'package:aurafit/services/meal_text_parser.dart';
import 'package:aurafit/services/oil.dart';
import 'package:aurafit/services/thali.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/food_icon.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/portion_wheel_picker.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:aurafit/widgets/speak_button.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'log_meal_egg.dart';
part 'log_meal_families.dart';

enum LogMealMode { search, text, saved, manual }

@immutable
class LogMealArgs {
  const LogMealArgs({
    this.day,
    this.meal,
    this.mode = LogMealMode.search,
    this.initialQuery = '',
    this.readNow = false,
  });

  final DateTime? day;
  final Meal? meal;
  final LogMealMode mode;

  /// What's searched for, or in [LogMealMode.text], the meal as typed.
  final String initialQuery;

  /// In [LogMealMode.text], read [initialQuery] straight away: it was typed
  /// on the Food tab already.
  final bool readNow;
}

/// Where a food's portion starts: how it was last logged, while that unit
/// still exists, or else its first portion.
({String unit, double count, OilLevel oil}) startPortion(
  FoodItem food,
  LastPortion? last,
) {
  if (last != null &&
      last.count > 0 &&
      food.portions.any((p) => p.unit == last.unit)) {
    return (
      unit: last.unit,
      count: last.count,
      oil: last.oil ?? food.defaultOil,
    );
  }
  final first = food.portions.first.unit;
  return (unit: first, count: first == 'g' ? 100 : 1, oil: food.defaultOil);
}

/// Something added while the logger is open: saved already, with its undo.
@immutable
class _Added {
  const _Added({
    required this.foodId,
    required this.name,
    required this.unit,
    required this.kcal,
    required this.proteinG,
    required this.undo,
  });

  final String? foodId;
  final String name;
  final String? unit;
  final double kcal;
  final double proteinG;
  final UndoAction undo;
}

Meal defaultMealForHour(int hour) {
  if (hour < 11) return Meal.breakfast;
  if (hour < 16) return Meal.lunch;
  if (hour < 19) return Meal.snack;
  return Meal.dinner;
}

/// Full meal logging screen supporting offline verified search (N1, N9),
/// AI text logging with edit-before-save & fallback (N2, N8), saved meals and
/// yesterday repeats (N3), and offline manual quick-add (N12).
class LogMealScreen extends ConsumerStatefulWidget {
  const LogMealScreen({super.key, this.args = const LogMealArgs()});

  final LogMealArgs args;

  /// How many loggers are open: a second one never opens over the first.
  static int _open = 0;

  /// A logger is open now.
  static bool get isOpen => _open > 0;

  @override
  ConsumerState<LogMealScreen> createState() => _LogMealScreenState();
}

class _LogMealScreenState extends ConsumerState<LogMealScreen> {
  late Meal _meal;
  late DateTime _day;
  late LogMealMode _mode;

  late final TextEditingController _searchCtrl;
  late final TextEditingController _textCtrl;
  final _manualNameCtrl = TextEditingController();
  final _manualKcalCtrl = TextEditingController();
  final _manualProteinCtrl = TextEditingController();
  final _manualCarbsCtrl = TextEditingController();
  final _manualFatCtrl = TextEditingController();
  final _manualGramsCtrl = TextEditingController(text: '100');

  List<FoodItem> _results = const [];
  bool _loadingFoods = true;

  bool _parsingText = false;
  MealParseFallbackReason? _fallbackReason;
  List<ParsedMealDraft>? _drafts;
  String? _manualError;
  bool _saveManualAsFavourite = false;

  /// What's been added since the logger opened, in order. Each is saved
  /// already; Done closes the logger with one Undo for all of it.
  final List<_Added> _tray = [];

  /// The part of the plate on show before anything is typed.
  ThaliPart _part = ThaliPart.staples;

  /// Closing: leaving no longer stops to hand back the tray.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    LogMealScreen._open++;
    final now = clock.now();
    _day = diaryDay(widget.args.day ?? now);
    _meal = widget.args.meal ?? defaultMealForHour(now.hour);
    _mode = widget.args.mode;
    _searchCtrl = TextEditingController(text: widget.args.initialQuery);
    _textCtrl = TextEditingController(
      text: widget.args.mode == LogMealMode.text
          ? widget.args.initialQuery
          : '',
    );
    unawaited(_runSearch(widget.args.initialQuery));
    if (widget.args.readNow && _mode == LogMealMode.text) {
      // After the first frame: reading starts with a setState.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_parseTextMeal());
      });
    }
  }

  @override
  void dispose() {
    LogMealScreen._open--;
    _searchCtrl.dispose();
    _textCtrl.dispose();
    _manualNameCtrl.dispose();
    _manualKcalCtrl.dispose();
    _manualProteinCtrl.dispose();
    _manualCarbsCtrl.dispose();
    _manualFatCtrl.dispose();
    _manualGramsCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    try {
      final results = await ref
          .read(foodRepositoryProvider)
          .search(query, limit: 40);
      if (mounted) {
        setState(() {
          _results = results;
          _loadingFoods = false;
        });
      }
    } catch (error, stack) {
      reportAuraError(error, stack, where: 'log_meal.search');
      if (mounted) setState(() => _loadingFoods = false);
    }
  }

  Future<void> _openFoodSheet(FoodItem food) async {
    final start = _startOf(food);
    final entry = await showAuraSheet<NewMealEntry>(
      context,
      builder: (_) =>
          _FoodPortionSheet(food: food, meal: _meal, day: _day, start: start),
    );
    if (entry != null) await _add(entry);
  }

  /// [food] as it was last logged, or its usual portion.
  ({String unit, double count, OilLevel oil}) _startOf(FoodItem food) =>
      startPortion(food, ref.read(lastPortionsProvider).value?[food.id]);

  /// Adds [food] in one tap, as it starts.
  Future<void> _quickAdd(FoodItem food) {
    final start = _startOf(food);
    final oil = food.hasOilChoice ? start.oil : null;
    final calc = food.calculate(
      unit: start.unit,
      count: start.count,
      oilLevel: oil,
    );
    return _add(
      NewMealEntry(
        foodId: food.id,
        name: food.name,
        meal: _meal,
        day: _day,
        portionUnit: start.unit,
        portionCount: start.count,
        oilLevel: oil,
        grams: calc.grams,
        kcal: calc.kcal,
        proteinG: calc.proteinG,
        carbsG: calc.carbsG,
        fatG: calc.fatG,
        source: EntrySource.search,
      ),
    );
  }

  /// Logs [entry], and puts it on the tray.
  Future<void> _add(NewMealEntry entry) async {
    if (!mounted) return;
    final undo = await ref.read(logRepositoryProvider).logEntry(entry);
    if (!mounted) return;
    HapticFeedback.selectionClick().ignore();
    setState(
      () => _tray.add(
        _Added(
          foodId: entry.foodId,
          name: entry.name,
          unit: entry.portionUnit,
          kcal: entry.kcal,
          proteinG: entry.proteinG,
          undo: undo,
        ),
      ),
    );
  }

  /// Takes [added] back off the day.
  Future<void> _remove(_Added added) async {
    await added.undo.undo();
    if (mounted) setState(() => _tray.remove(added));
  }

  /// Closes the logger, handing back one Undo for everything added, and
  /// [last] when a whole meal was just logged.
  void _finish([UndoAction? last]) {
    if (_leaving) return;
    final actions = [for (final added in _tray) added.undo, ?last];
    final meal = _meal.label.toLowerCase();
    final message = switch ((_tray.length, last)) {
      (0, final last?) => last.message,
      (1, null) => _tray.single.undo.message,
      (final n, null) => 'Logged $n items to $meal',
      (final n, final last?) => '${last.message}, and $n more',
    };
    setState(() => _leaving = true);
    final nav = Navigator.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nav.pop(
        actions.isEmpty
            ? null
            : UndoAction(
                message: message,
                undo: () async {
                  for (final action in actions.reversed) {
                    await action.undo();
                  }
                },
              ),
      );
    });
  }

  /// The one Egg page, on the way that was asked for.
  Future<void> _openEgg([EggAsk? ask]) async {
    FocusScope.of(context).unfocus();
    final entries = await showAuraSheet<List<NewMealEntry>>(
      context,
      scrolls: false,
      builder: (_) => _EggSheet(meal: _meal, day: _day, ask: ask),
    );
    for (final entry in entries ?? const <NewMealEntry>[]) {
      await _add(entry);
    }
  }

  /// Chicken or paneer: every way they come, and building your own.
  Future<void> _openFamily(FoodFamily family) async {
    final foods = await ref.read(foodsByIdProvider.future);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    await showAuraSheet<void>(
      context,
      builder: (context) => _FamilySheet(
        family: family,
        foods: foods,
        rowFor: (food, refresh) => _FoodRow(
          food: food,
          start: _startOf(food),
          added: _tray.where((a) => a.foodId == food.id).length,
          onOpen: () async {
            await _openFoodSheet(food);
            refresh();
          },
          onAdd: () async {
            await _quickAdd(food);
            refresh();
          },
        ),
        onBuild: () => _openBuilder(family.builder),
        built: () => _tray
            .where((a) => a.foodId == null && family.builder.made(a.name))
            .length,
      ),
    );
  }

  /// Chicken or paneer made from what went in.
  Future<void> _openBuilder(DishBuilder builder) async {
    final entry = await showAuraSheet<NewMealEntry>(
      context,
      scrolls: false,
      builder: (context) => switch (builder) {
        DishBuilder.chicken => _CutSheet(
          cuts: Cut.chicken,
          meal: _meal,
          day: _day,
        ),
        DishBuilder.paneer => _CutSheet(
          cuts: Cut.paneers,
          meal: _meal,
          day: _day,
        ),
      },
    );
    if (entry != null) await _add(entry);
  }

  Future<void> _openTray() => showAuraSheet<void>(
    context,
    builder: (context) => _TraySheet(
      meal: _meal,
      tray: _tray,
      onRemove: _remove,
      onDone: () {
        Navigator.of(context).pop();
        _finish();
      },
    ),
  );

  Future<void> _parseTextMeal() async {
    final raw = _textCtrl.text.trim();
    if (raw.isEmpty || _parsingText) return;
    setState(() {
      _parsingText = true;
      _fallbackReason = null;
      _drafts = null;
    });
    try {
      final drafts = await ref.read(mealTextParserProvider).parse(raw);
      if (!mounted) return;
      setState(() {
        _drafts = drafts;
        _parsingText = false;
      });
    } on MealParseFallbackException catch (error) {
      if (!mounted) return;
      setState(() {
        _fallbackReason = error.reason;
        _parsingText = false;
      });
    } catch (error, stack) {
      reportAuraError(error, stack, where: 'log_meal.parse');
      if (!mounted) return;
      setState(() {
        _fallbackReason = MealParseFallbackReason.aiUnavailable;
        _parsingText = false;
      });
    }
  }

  Future<void> _saveDrafts() async {
    final drafts = _drafts;
    if (drafts == null || drafts.isEmpty) return;
    final logs = ref.read(logRepositoryProvider);
    final entries = [
      for (final d in drafts)
        NewMealEntry(
          foodId: d.matchedFood?.id,
          name: d.name,
          meal: _meal,
          day: _day,
          portionUnit: d.portionUnit,
          portionCount: d.portionCount,
          oilLevel: d.oilLevel,
          grams: d.grams,
          kcal: d.kcal,
          proteinG: d.proteinG,
          carbsG: d.carbsG,
          fatG: d.fatG,
          source: EntrySource.text,
        ),
    ];
    final undo = await logs.logEntries(
      entries,
      summaryLabel:
          'Logged ${entries.length} ${entries.length == 1 ? 'item' : 'items'}',
    );
    if (mounted) _finish(undo);
  }

  Future<void> _saveManual() async {
    // Just the calories will do.
    final typed = _manualNameCtrl.text.trim();
    final name = typed.isEmpty ? 'Quick add' : typed;
    final kcal = double.tryParse(_manualKcalCtrl.text.trim());
    if (kcal == null || kcal < 0 || kcal > 10000) {
      setState(
        () => _manualError = 'Enter calories between 0 and 10,000 kcal.',
      );
      return;
    }
    final protein = double.tryParse(_manualProteinCtrl.text.trim()) ?? 0;
    final carbs = double.tryParse(_manualCarbsCtrl.text.trim()) ?? 0;
    final fat = double.tryParse(_manualFatCtrl.text.trim()) ?? 0;
    final grams = double.tryParse(_manualGramsCtrl.text.trim()) ?? 100;
    if (protein < 0 || carbs < 0 || fat < 0 || grams <= 0 || grams > 5000) {
      setState(() => _manualError = 'Check the gram numbers entered.');
      return;
    }

    final logs = ref.read(logRepositoryProvider);
    if (_saveManualAsFavourite) {
      await logs.saveMealTemplate(
        name: name,
        items: [
          SavedMealDraftItem(
            name: name,
            portionUnit: 'serving',
            portionCount: 1,
            grams: grams,
            kcal: kcal,
            proteinG: protein,
            carbsG: carbs,
            fatG: fat,
          ),
        ],
      );
    }
    final undo = await logs.logEntry(
      NewMealEntry(
        name: name,
        meal: _meal,
        day: _day,
        portionUnit: 'serving',
        portionCount: 1,
        grams: grams,
        kcal: kcal,
        proteinG: protein,
        carbsG: carbs,
        fatG: fat,
        source: EntrySource.manual,
      ),
    );
    if (mounted) _finish(undo);
  }

  void _jumpToFallbackSearch() {
    final seed = _textCtrl.text.trim();
    final firstPart = seed.split(RegExp(r'[,\n]+')).first.trim();
    _searchCtrl.text = firstPart;
    setState(() => _mode = LogMealMode.search);
    unawaited(_runSearch(firstPart));
  }

  void _jumpToFallbackManual() {
    final seed = _textCtrl.text.trim();
    if (_manualNameCtrl.text.isEmpty && seed.isNotEmpty) {
      _manualNameCtrl.text = seed.length > 80 ? seed.substring(0, 80) : seed;
    }
    setState(() => _mode = LogMealMode.manual);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _tray.isEmpty || _leaving,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _finish();
    },
    child: Scaffold(
      appBar: AppBar(
        title: FitTitle('Log ${_meal.label.toLowerCase()}'),
        actions: const [SizedBox(width: 20)],
      ),
      extendBody: true,
      bottomNavigationBar: _tray.isEmpty
          ? null
          : _TrayBar(
              meal: _meal,
              tray: _tray,
              onOpen: _openTray,
              onDone: _finish,
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: ChipRow(
              children: [
                for (final m in Meal.inDayOrder)
                  AuraChip(
                    m.label,
                    selected: _meal == m,
                    onTap: () {
                      HapticFeedback.selectionClick().ignore();
                      setState(() => _meal = m);
                    },
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AuraSeg<LogMealMode>(
              expand: true,
              options: const {
                LogMealMode.search: 'Search',
                LogMealMode.text: 'AI',
                LogMealMode.saved: 'Saved',
                LogMealMode.manual: 'Quick add',
              },
              selected: _mode,
              onSelect: (mode) => setState(() => _mode = mode),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: switch (_mode) {
              LogMealMode.search => _buildSearchTab(),
              LogMealMode.text => _buildTextTab(),
              LogMealMode.saved => _buildSavedTab(),
              LogMealMode.manual => _buildManualTab(),
            },
          ),
        ],
      ),
    ),
  );

  /// The lists' margins, clear of the tray and the keyboard.
  EdgeInsets get _pad =>
      EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom);

  Widget _buildSearchTab() => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: TextField(
          controller: _searchCtrl,
          autofocus: widget.args.initialQuery.isEmpty,
          textInputAction: TextInputAction.search,
          onChanged: _runSearch,
          style: Theme.of(context).textTheme.titleMedium,
          decoration: InputDecoration(
            hintText: 'Search foods',
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 20, right: 12),
              child: AuraIcon(AuraIcons.search, size: 22),
            ),
            prefixIconConstraints: const BoxConstraints(),
            suffixIcon: _searchCtrl.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const AuraIcon(AuraIcons.close, size: 20),
                    onPressed: () {
                      _searchCtrl.clear();
                      unawaited(_runSearch(''));
                    },
                  ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Expanded(
        child: _searchCtrl.text.trim().isEmpty
            ? _buildStart()
            : _loadingFoods
            ? const Center(child: CircularProgressIndicator())
            : _buildResults() ??
                  _EmptySearch(
                    query: _searchCtrl.text.trim(),
                    onQuickAdd: () {
                      _manualNameCtrl.text = _searchCtrl.text.trim();
                      setState(() => _mode = LogMealMode.manual);
                    },
                    onTypeWithAi: () {
                      _textCtrl.text = _searchCtrl.text.trim();
                      setState(() => _mode = LogMealMode.text);
                    },
                  ),
      ),
    ],
  );

  /// What the search found, or null for nothing. An egg, however it was
  /// made, is one card, then the other dishes with egg in them. Typing just
  /// chicken or paneer shows only its family's card. With more words
  /// ("paneer tikka"), what was found comes after the card.
  Widget? _buildResults() {
    final egg = eggAskFor(_searchCtrl.text);
    if (egg != null) return _buildEggResults(egg);
    final match = familyFor(_searchCtrl.text);
    final foods = match != null && match.only ? const <FoodItem>[] : _results;
    if (match == null && foods.isEmpty) return null;
    return _resultList([
      if (match != null)
        (
          ValueKey('family ${match.family.name}'),
          _FamilyCard(
            family: match.family,
            onTap: () => _openFamily(match.family),
          ),
        ),
      for (final food in foods) (ValueKey(food.id), _foodRow(food)),
    ]);
  }

  /// The Egg card, and the dishes with egg in them: every one for just
  /// "egg", else those that were found ("omelette": bread omelette). A dish
  /// that was named ("egg biryani") comes before the card.
  Widget _buildEggResults(EggAsk ask) {
    final all = ref.watch(foodsByIdProvider).value ?? const {};
    final withEgg = [for (final number in eggDishes) foodIdFor(number)];
    final foods = ask.only && ask.way == null
        ? [for (final id in withEgg) ?all[id]]
        : [
            for (final food in _results)
              if (ask.only
                  ? withEgg.contains(food.id)
                  : !eggPageFoods.contains(food.id))
                food,
          ];
    final card = (
      const ValueKey('egg'),
      _EggCard(way: ask.way, onTap: () => _openEgg(ask)),
    );
    final rows = [
      for (final food in foods) (ValueKey(food.id), _foodRow(food)),
    ];
    if (!ask.only) return _resultList([...rows, card]);
    return _resultList([
      card,
      if (rows.isNotEmpty)
        (
          const ValueKey('egg dishes'),
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 2),
            child: Text(
              'Dishes with egg',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      ...rows,
    ]);
  }

  /// Search results, one under the other: a line between two foods, and
  /// room around a card or a heading.
  Widget _resultList(List<(Key, Widget)> items) => ListView.separated(
    padding: _pad,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    itemCount: items.length,
    separatorBuilder: (_, i) =>
        items[i].$2 is _FoodRow && items[i + 1].$2 is _FoodRow
        ? const Divider()
        : const SizedBox(height: 6),
    itemBuilder: (context, index) {
      final (key, child) = items[index];
      // Keyed by food, so new results rise in as you type.
      return Entrance(
        key: key,
        index: index,
        step: const Duration(milliseconds: 24),
        rise: 12,
        child: child,
      );
    },
  );

  /// A food to tap for its portions, with + to add it as it was last logged.
  Widget _foodRow(FoodItem food) => _FoodRow(
    food: food,
    start: startPortion(food, ref.watch(lastPortionsProvider).value?[food.id]),
    added: _tray.where((a) => a.foodId == food.id).length,
    onOpen: () => eggPageFoods.contains(food.id)
        ? _openEgg(EggAsk.food(food))
        : _openFoodSheet(food),
    onAdd: () => _quickAdd(food),
  );

  /// Before anything is typed: what you usually have at this meal, and a
  /// plate, part by part.
  Widget _buildStart() {
    final foods = ref.watch(foodsByIdProvider).value;
    if (foods == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final usual = [
      for (final id in ref.watch(usualFoodsProvider(_meal)).value ?? const [])
        ?foods[id],
    ];
    final diet = ref.watch(profileProvider).value?.dietType;
    // In the protein row, eggs, chicken and paneer are one card each.
    final protein = _part == ThaliPart.protein;
    final eggs = protein && diet != DietType.veg && diet != DietType.vegan;
    final families = [
      for (final family in FoodFamily.values)
        if (protein && family.fits(diet)) family,
    ];
    final inFamilies = {
      if (eggs) ...eggPageFoods,
      for (final family in families) ...family.foodIds,
    };
    final plate = [
      for (final id in thaliFoodIds(_part, diet))
        if (!inFamilies.contains(id)) ?foods[id],
    ];
    Widget heading(String words) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Text(words, style: Theme.of(context).textTheme.titleMedium),
    );
    return ListView(
      padding: _pad,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (usual.isNotEmpty) ...[
          heading('Often at ${_meal.label.toLowerCase()}'),
          for (final (i, food) in usual.indexed) ...[
            if (i > 0) const Divider(),
            _foodRow(food),
          ],
          const SizedBox(height: 10),
        ],
        heading('Build a plate'),
        SizedBox(
          height: ChipRow.heightOf(context),
          child: OverflowBox(
            maxWidth: MediaQuery.sizeOf(context).width,
            child: ChipRow(
              children: [
                for (final part in ThaliPart.values)
                  AuraChip(
                    part.label,
                    selected: _part == part,
                    onTap: () => setState(() => _part = part),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        if (eggs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _EggCard(onTap: _openEgg),
          ),
        for (final family in families)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _FamilyCard(
              family: family,
              onTap: () => _openFamily(family),
            ),
          ),
        for (final (i, food) in plate.indexed) ...[
          if (i > 0) const Divider(),
          _foodRow(food),
        ],
        const SizedBox(height: 10),
        Text(
          'Tap + to add a dish as you last had it, or tap the dish to change '
          'how much.',
          style: AuraType.body(14, height: 1.35, color: AuraColors.soft),
        ),
      ],
    );
  }

  Widget _buildTextTab() {
    final drafts = _drafts;
    final text = Theme.of(context).textTheme;
    final soft = AuraType.body(16, color: AuraColors.soft);
    return ListView(
      padding: _pad,
      children: [
        if (drafts == null) ...[
          Text(
            'Type it any way you like, or say it. AI reads it, the food list '
            'supplies the numbers wherever a dish matches, and you check it '
            'all before it’s saved.',
            style: soft,
          ),
          const SizedBox(height: 12),
        ],
        Stack(
          children: [
            TextField(
              controller: _textCtrl,
              minLines: 3,
              maxLines: 5,
              maxLength: maxMealTextLength,
              enabled: !_parsingText,
              style: AuraType.body(17, color: AuraColors.ink),
              decoration: InputDecoration(
                hintText: '2 toast with butter, 1 bowl of lentils, salad',
                hintMaxLines: 6,
                hintStyle: AuraType.body(17, color: AuraColors.hint),
                counterText: '',
                contentPadding: const EdgeInsets.fromLTRB(16, 14, 62, 14),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: SpeakButton(
                controller: _textCtrl,
                onHeard: _parseTextMeal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AuraKey(
          _parsingText ? 'Reading…' : 'Read it',
          icon: AuraIcons.spark,
          onPressed: _parsingText ? null : _parseTextMeal,
        ),
        if (_fallbackReason case final reason?) ...[
          const SizedBox(height: 16),
          AuraCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(switch (reason) {
                  MealParseFallbackReason.offline =>
                    'You’re offline right now.',
                  MealParseFallbackReason.dailyLimitReached =>
                    'That’s today’s AI reading used up.',
                  MealParseFallbackReason.signedOut =>
                    'Sign in to have AI read your meals.',
                  MealParseFallbackReason.aiUnavailable =>
                    'AI can’t be reached right now.',
                }, style: text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Search and quick add work offline, just as fast.',
                  style: soft,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: AuraKey(
                        'Search foods',
                        small: true,
                        fill: true,
                        onPressed: _jumpToFallbackSearch,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AuraKey(
                        'Quick add',
                        tone: KeyTone.white,
                        small: true,
                        fill: true,
                        onPressed: _jumpToFallbackManual,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (drafts != null) ...[
          const SizedBox(height: 18),
          if (drafts.isEmpty)
            Text(
              'No food or drink was spotted in that. Try searching, or quick '
              'add.',
              style: soft,
            )
          else ...[
            SectionHead('Check your ${_meal.label.toLowerCase()}'),
            const SizedBox(height: 2),
            Text('Change anything first.', style: soft),
            for (var i = 0; i < drafts.length; i++) ...[
              const SizedBox(height: 10),
              _DraftItemCard(
                draft: drafts[i],
                onChanged: (updated) => setState(() {
                  final next = [...drafts];
                  next[i] = updated;
                  _drafts = next;
                }),
                onRemove: () => setState(() {
                  final next = [...drafts]..removeAt(i);
                  _drafts = next;
                }),
              ),
            ],
            const SizedBox(height: 14),
            AuraKey(
              'Save ${drafts.length} '
              '${drafts.length == 1 ? 'item' : 'items'} '
              '(${formatWhole(drafts.fold<double>(0, (s, d) => s + d.kcal).round())} kcal)',
              onPressed: _saveDrafts,
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildSavedTab() {
    final text = Theme.of(context).textTheme;
    final soft = AuraType.body(16, color: AuraColors.soft);
    final savedAsync = ref.watch(savedMealsProvider);
    final prevDay = DateTime(_day.year, _day.month, _day.day - 1);
    final prev =
        ref.watch(daySummaryProvider(prevDay)).value?.entriesFor(_meal) ??
        const <MealEntryRow>[];
    return ListView(
      padding: _pad,
      children: [
        if (prev.isNotEmpty) ...[
          AuraCard(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Yesterday’s ${_meal.label.toLowerCase()}',
                  style: text.titleMedium,
                ),
                Text(
                  '${prev.map((e) => e.name).join(', ')} · '
                  '${formatWhole(prev.fold<double>(0, (s, e) => s + e.kcal).round())} kcal',
                  style: text.bodyMedium?.copyWith(color: AuraColors.soft),
                ),
                const SizedBox(height: 12),
                AuraKey(
                  'Repeat in one tap',
                  icon: AuraIcons.sync,
                  tone: KeyTone.white,
                  small: true,
                  fill: true,
                  onPressed: () async {
                    final undo = await ref
                        .read(logRepositoryProvider)
                        .repeatYesterdayMeal(day: _day, meal: _meal);
                    if (undo != null && mounted) _finish(undo);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        const SectionHead('Saved meals'),
        const SizedBox(height: 4),
        switch (savedAsync) {
          AsyncData(value: final bundles) when bundles.isEmpty => Text(
            'None yet. Save a dish from Search, or tap the bookmark on a meal '
            'on the Food tab.',
            style: soft,
          ),
          AsyncData(value: final bundles) => Column(
            children: [
              for (final (i, bundle) in bundles.indexed) ...[
                if (i > 0) const Divider(),
                AuraRow(
                  leading: const IconSquare(AuraIcons.bookmark),
                  title: bundle.meal.name,
                  maxTitleLines: null,
                  subtitle:
                      '${formatWhole(bundle.totalKcal.round())} kcal · '
                      '${formatDecimal(bundle.totalProteinG, places: 1)} g '
                      'protein',
                  trailing: [
                    IconButton(
                      tooltip: 'Remove saved meal',
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final undo = await ref
                            .read(logRepositoryProvider)
                            .deleteSavedMeal(bundle);
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(undo.message),
                            action: SnackBarAction(
                              label: 'Undo',
                              onPressed: undo.undo,
                            ),
                          ),
                        );
                      },
                      icon: const AuraIcon(
                        AuraIcons.trash,
                        size: 20,
                        color: AuraColors.soft,
                      ),
                    ),
                    AuraKey(
                      'Log',
                      small: true,
                      onPressed: () async {
                        final undo = await ref
                            .read(logRepositoryProvider)
                            .logSavedMeal(
                              bundle: bundle,
                              day: _day,
                              meal: _meal,
                            );
                        if (mounted) _finish(undo);
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ],
    );
  }

  Widget _buildManualTab() {
    final digits = [
      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,1}')),
    ];
    const number = TextInputType.numberWithOptions(decimal: true);
    Widget small(TextEditingController controller, String label) => TextField(
      controller: controller,
      keyboardType: number,
      inputFormatters: digits,
      decoration: InputDecoration(labelText: label, suffixText: 'g'),
    );
    Widget pair(Widget left, Widget right) {
      if (MediaQuery.textScalerOf(context).scale(16) > 20) {
        return Column(children: [left, const SizedBox(height: 10), right]);
      }
      return Row(
        children: [
          Expanded(child: left),
          const SizedBox(width: 8),
          Expanded(child: right),
        ],
      );
    }

    return ListView(
      padding: _pad,
      children: [
        Text(
          'Just the calories, from the label. The rest is up to you.',
          style: AuraType.body(16, color: AuraColors.soft),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _manualKcalCtrl,
          autofocus: _manualKcalCtrl.text.isEmpty,
          keyboardType: number,
          inputFormatters: digits,
          textInputAction: TextInputAction.next,
          style: AuraType.tall(54, color: AuraColors.ink, height: 1),
          decoration: InputDecoration(
            labelText: 'Calories',
            floatingLabelBehavior: FloatingLabelBehavior.always,
            hintText: '0',
            hintStyle: AuraType.tall(54, color: AuraColors.mist, height: 1),
            suffixText: 'kcal',
            contentPadding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _manualNameCtrl,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Dish name (optional)'),
            ),
          ),
        ),
        const SizedBox(height: 10),
        pair(
          small(_manualProteinCtrl, 'Protein'),
          small(_manualGramsCtrl, 'Amount'),
        ),
        const SizedBox(height: 10),
        pair(
          small(_manualCarbsCtrl, 'Carbs'),
          small(_manualFatCtrl, 'Fat'),
        ),
        const SizedBox(height: 4),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _saveManualAsFavourite,
          onChanged: (v) => setState(() => _saveManualAsFavourite = v ?? false),
          title: Text(
            'Also save it to my meals',
            style: AuraType.body(16, color: AuraColors.ink),
          ),
        ),
        if (_manualError case final err?) ...[
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: Text(
              err,
              style: AuraType.body(
                15,
                weight: FontWeight.w500,
                height: 1.3,
                color: AuraColors.amber,
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        AuraKey('Add to ${_meal.label.toLowerCase()}', onPressed: _saveManual),
      ],
    );
  }
}

class _EmptySearch extends StatelessWidget {
  const _EmptySearch({
    required this.query,
    required this.onQuickAdd,
    required this.onTypeWithAi,
  });

  final String query;
  final VoidCallback onQuickAdd;
  final VoidCallback onTypeWithAi;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
    children: [
      AuraCard(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'No verified match for “$query”',
              textAlign: TextAlign.center,
              style: headingStyle(context, 18),
            ),
            const SizedBox(height: 6),
            Text(
              'Add it by hand in seconds, or describe it to AI.',
              textAlign: TextAlign.center,
              style: AuraType.body(16, color: AuraColors.soft),
            ),
            const SizedBox(height: 16),
            AuraKey('Quick add by hand', onPressed: onQuickAdd),
            const SizedBox(height: 4),
            AuraKey(
              'Describe it to AI instead',
              tone: KeyTone.link,
              onPressed: onTypeWithAi,
            ),
          ],
        ),
      ),
    ],
  );
}

/// One food AI read, to check: how much, how oily, or not at all.
class _DraftItemCard extends StatefulWidget {
  const _DraftItemCard({
    required this.draft,
    required this.onChanged,
    required this.onRemove,
  });

  final ParsedMealDraft draft;
  final ValueChanged<ParsedMealDraft> onChanged;
  final VoidCallback onRemove;

  @override
  State<_DraftItemCard> createState() => _DraftItemCardState();
}

class _DraftItemCardState extends State<_DraftItemCard> {
  /// The strip of numbers and the units are open, when − and + won't do.
  bool _open = false;

  void _step(int by) {
    final draft = widget.draft;
    final steps = wheelStepsForUnit(draft.portionUnit);
    final next = by > 0
        ? steps.where((v) => v > draft.portionCount + 0.001).firstOrNull
        : steps.where((v) => v < draft.portionCount - 0.001).lastOrNull;
    if (next != null) widget.onChanged(draft.adjust(count: next));
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final onChanged = widget.onChanged;
    final verified = draft.isVerifiedMatch;
    final portions =
        draft.matchedFood?.portions ??
        [
          FoodPortion(
            unit: draft.portionUnit,
            grams: draft.portionCount > 0
                ? draft.grams / draft.portionCount
                : draft.grams,
          ),
          if (draft.portionUnit != 'g') const FoodPortion(unit: 'g', grams: 1),
        ];
    final showOil =
        draft.matchedFood == null || draft.matchedFood!.hasOilChoice;
    final amount = portionLabel(draft.portionCount, draft.portionUnit);

    return AuraCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      draft.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        AuraIcon(
                          verified ? AuraIcons.check : AuraIcons.spark,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            verified
                                ? 'Verified food match'
                                : 'AI estimate, tap to adjust',
                            style: AuraType.body(
                              14,
                              height: 1.3,
                              color: AuraColors.soft,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (draft.confidence == ParseConfidence.low)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Not sure about this one: check how much.',
                          style: AuraType.body(
                            14,
                            weight: FontWeight.w600,
                            height: 1.3,
                            color: AuraColors.volt,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      CountUp(
                        value: draft.kcal,
                        fromZero: false,
                        format: (v) => formatWhole(v.round()),
                        style: AuraType.tall(
                          32,
                          color: AuraColors.ink,
                          height: 1,
                        ),
                      ),
                      Text(
                        ' kcal',
                        style: AuraType.body(
                          12,
                          height: 1,
                          color: AuraColors.soft,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatDecimal(draft.proteinG, places: 1)} g protein',
                    style: AuraType.body(
                      13,
                      height: 1.2,
                      color: AuraColors.soft,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StepKeys(
                    value: amount,
                    less: 'Less ${draft.name}',
                    more: 'More ${draft.name}',
                    onLess: () => _step(-1),
                    onMore: () => _step(1),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _open = !_open),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: 48,
                          minWidth: 48,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            amount,
                            textAlign: TextAlign.center,
                            style: AuraType.body(
                              15,
                              weight: FontWeight.w600,
                              height: 1.2,
                              color: AuraColors.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Change the amount',
                isSelected: _open,
                onPressed: () => setState(() => _open = !_open),
                icon: const AuraIcon(AuraIcons.pencil, size: 20),
              ),
              IconButton(
                tooltip: 'Remove item',
                onPressed: widget.onRemove,
                icon: const AuraIcon(
                  AuraIcons.close,
                  size: 20,
                  color: AuraColors.ink,
                ),
              ),
            ],
          ),
          if (_open) ...[
            const SizedBox(height: 8),
            // On white, so its own chips and strip show.
            DecoratedBox(
              decoration: const BoxDecoration(
                color: AuraColors.white,
                borderRadius: BorderRadius.all(Radius.circular(24)),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(24)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: PortionWheelPicker(
                    inset: 12,
                    portions: portions,
                    selectedUnit: draft.portionUnit,
                    count: draft.portionCount,
                    onUnitChanged: (p) {
                      final nextCount = p.unit == 'g' ? 100.0 : 1.0;
                      final food = draft.matchedFood;
                      if (food != null) {
                        final calc = food.calculate(
                          unit: p.unit,
                          count: nextCount,
                          oilLevel: draft.oilLevel,
                        );
                        onChanged(
                          ParsedMealDraft(
                            matchedFood: food,
                            name: draft.name,
                            portionUnit: p.unit,
                            portionCount: nextCount,
                            oilLevel: draft.oilLevel,
                            grams: calc.grams,
                            kcal: calc.kcal,
                            proteinG: calc.proteinG,
                            carbsG: calc.carbsG,
                            fatG: calc.fatG,
                            confidence: draft.confidence,
                          ),
                        );
                      } else {
                        final nextGrams = (p.grams * nextCount).clamp(
                          1.0,
                          5000.0,
                        );
                        final ratio = draft.grams > 0
                            ? nextGrams / draft.grams
                            : 1.0;
                        onChanged(
                          ParsedMealDraft(
                            matchedFood: null,
                            name: draft.name,
                            portionUnit: p.unit,
                            portionCount: nextCount,
                            oilLevel: draft.oilLevel,
                            grams: nextGrams,
                            kcal: draft.kcal * ratio,
                            proteinG: draft.proteinG * ratio,
                            carbsG: draft.carbsG * ratio,
                            fatG: draft.fatG * ratio,
                            confidence: draft.confidence,
                          ),
                        );
                      }
                    },
                    onCountChanged: (c) => onChanged(draft.adjust(count: c)),
                  ),
                ),
              ),
            ),
          ],
          if (showOil) ...[
            const SizedBox(height: 10),
            OilSelectorBar(
              onWhite: false,
              selected: draft.oilLevel,
              onChanged: (level) => onChanged(draft.adjust(oil: level)),
            ),
          ],
        ],
      ),
    );
  }
}

class _FoodPortionSheet extends ConsumerStatefulWidget {
  const _FoodPortionSheet({
    required this.food,
    required this.meal,
    required this.day,
    required this.start,
  });

  final FoodItem food;
  final Meal meal;
  final DateTime day;

  /// Where the portion starts: how it was last logged, or the usual one.
  final ({String unit, double count, OilLevel oil}) start;

  @override
  ConsumerState<_FoodPortionSheet> createState() => _FoodPortionSheetState();
}

class _FoodPortionSheetState extends ConsumerState<_FoodPortionSheet> {
  late String _unit;
  late OilLevel _oil;
  double _count = 1;

  bool get _hasCookingOil => widget.food.hasOilChoice;

  @override
  void initState() {
    super.initState();
    _unit = widget.start.unit;
    _oil = widget.start.oil;
    _count = widget.start.count;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveOil = _hasCookingOil ? _oil : null;
    final calc = widget.food.calculate(
      unit: _unit,
      count: _count,
      oilLevel: effectiveOil,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(widget.food.name),
        if (widget.food.assumption.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            'Assumes: ${noteWords(widget.food.assumption)}',
            style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
          ),
        ],
        const SizedBox(height: 14),
        DishNumbers(
          kcal: calc.kcal,
          proteinG: calc.proteinG,
          carbsG: calc.carbsG,
          fatG: calc.fatG,
        ),
        const SizedBox(height: 12),
        PortionWheelPicker(
          portions: widget.food.portions,
          selectedUnit: _unit,
          count: _count,
          onUnitChanged: (p) {
            setState(() {
              _unit = p.unit;
              _count = p.unit == 'g' ? 100 : 1;
            });
          },
          onCountChanged: (next) => setState(() => _count = next),
        ),
        if (_hasCookingOil) ...[
          const _FieldLabel('Oil & butter'),
          OilSelectorBar(
            selected: _oil,
            onChanged: (level) => setState(() => _oil = level),
          ),
        ],
        const SizedBox(height: 16),
        AuraKey(
          'Add to ${widget.meal.label.toLowerCase()}',
          onPressed: () => Navigator.of(context).pop(
            NewMealEntry(
              foodId: widget.food.id,
              name: widget.food.name,
              meal: widget.meal,
              day: widget.day,
              portionUnit: _unit,
              portionCount: _count,
              oilLevel: effectiveOil,
              grams: calc.grams,
              kcal: calc.kcal,
              proteinG: calc.proteinG,
              carbsG: calc.carbsG,
              fatG: calc.fatG,
              source: EntrySource.search,
            ),
          ),
        ),
        const SizedBox(height: 4),
        AuraKey(
          'Save to my meals',
          icon: AuraIcons.bookmark,
          tone: KeyTone.link,
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            await ref
                .read(logRepositoryProvider)
                .saveMealTemplate(
                  name: widget.food.name,
                  items: [
                    SavedMealDraftItem(
                      foodId: widget.food.id,
                      name: widget.food.name,
                      portionUnit: _unit,
                      portionCount: _count,
                      oilLevel: effectiveOil,
                      grams: calc.grams,
                      kcal: calc.kcal,
                      proteinG: calc.proteinG,
                      carbsG: calc.carbsG,
                      fatG: calc.fatG,
                    ),
                  ],
                );
            if (!mounted) return;
            messenger.showSnackBar(
              SnackBar(
                content: Text('${widget.food.name} saved to your meals.'),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 8),
    child: Text(words, style: Theme.of(context).textTheme.titleSmall),
  );
}

/// A dish's calories, big, with its protein, carbs and fat beside them. They
/// count to their new values whenever the portion changes.
class DishNumbers extends StatelessWidget {
  const DishNumbers({
    super.key,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final double kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  @override
  Widget build(BuildContext context) {
    final soft = AuraType.body(14, height: 1.2, color: AuraColors.soft);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                CountUp(
                  value: kcal,
                  fromZero: false,
                  format: (v) => formatWhole(v.round()),
                  style: AuraType.tall(
                    80,
                    color: AuraColors.volt,
                    height: 0.86,
                  ),
                ),
                Text(' kcal', style: AuraType.body(16, color: AuraColors.soft)),
              ],
            ),
          ),
          for (final (name, grams) in [
            ('Protein', proteinG),
            ('Carbs', carbsG),
            ('Fat', fatG),
          ]) ...[
            const SizedBox(width: 18),
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: soft),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      CountUp(
                        value: grams,
                        fromZero: false,
                        format: (v) => formatDecimal(v, places: 1),
                        style: AuraType.tall(
                          23,
                          color: AuraColors.ink,
                          height: 1,
                        ),
                      ),
                      Text(' g', style: soft),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Sheet opened when tapping any logged meal entry, for its portion, oil or
/// meal, or to remove it with Undo (PRD N11).
Future<UndoAction?> showEditMealEntrySheet(
  BuildContext context,
  MealEntryRow entry,
) => showAuraSheet<UndoAction>(
  context,
  builder: (context) => _EditMealEntrySheet(entry: entry),
);

class _EditMealEntrySheet extends ConsumerStatefulWidget {
  const _EditMealEntrySheet({required this.entry});

  final MealEntryRow entry;

  @override
  ConsumerState<_EditMealEntrySheet> createState() =>
      _EditMealEntrySheetState();
}

class _EditMealEntrySheetState extends ConsumerState<_EditMealEntrySheet> {
  late Meal _meal;
  late String _unit;
  late OilLevel _oil;
  late double _count;
  FoodItem? _food;

  @override
  void initState() {
    super.initState();
    _meal = widget.entry.meal;
    _unit = widget.entry.portionUnit ?? 'g';
    _oil = widget.entry.oilLevel ?? OilLevel.home;
    _count = widget.entry.portionCount ?? widget.entry.grams;
    final foodId = widget.entry.foodId;
    if (foodId != null) {
      unawaited(
        ref.read(foodRepositoryProvider).byId(foodId).then((found) {
          if (mounted && found != null) setState(() => _food = found);
        }),
      );
    }
  }

  bool get _hasCookingOil {
    final food = _food;
    if (food != null) return food.hasOilChoice;
    return widget.entry.oilLevel != null;
  }

  List<FoodPortion> get _portions {
    final food = _food;
    if (food != null) return food.portions;
    final origUnit = widget.entry.portionUnit;
    final origCount = widget.entry.portionCount ?? 1.0;
    final unitGrams = origUnit == null || origUnit == 'g'
        ? 1.0
        : (origCount > 0 ? widget.entry.grams / origCount : widget.entry.grams);
    return [
      if (origUnit != null && origUnit != 'g')
        FoodPortion(unit: origUnit, grams: unitGrams),
      const FoodPortion(unit: 'g', grams: 1),
    ];
  }

  CalculatedNutrients _recalculate() {
    final effectiveOil = _hasCookingOil ? _oil : null;
    final food = _food;
    if (food != null) {
      return food.calculate(unit: _unit, count: _count, oilLevel: effectiveOil);
    }
    final chosenPortion = _portions.firstWhere(
      (p) => p.unit == _unit,
      orElse: () => const FoodPortion(unit: 'g', grams: 1),
    );
    final grams = (chosenPortion.grams * _count).clamp(0.5, 5000.0);
    final ratio = widget.entry.grams > 0 ? grams / widget.entry.grams : 1.0;
    final protein = widget.entry.proteinG * ratio;
    final carbs = widget.entry.carbsG * ratio;
    var fat = widget.entry.fatG * ratio;
    var kcal = widget.entry.kcal * ratio;

    final origOil = widget.entry.oilLevel ?? OilLevel.home;
    if (_hasCookingOil && _oil != origOil) {
      final deltaPer100g = _stepFor(_oil) - _stepFor(origOil);
      final newFat = (fat + deltaPer100g * (grams / 100.0)).clamp(0.0, 500.0);
      kcal = (kcal + (newFat - fat) * 9.0).clamp(0.0, 10000.0);
      fat = newFat;
    }
    return CalculatedNutrients(
      grams: grams,
      kcal: kcal,
      proteinG: protein,
      carbsG: carbs,
      fatG: fat,
    );
  }

  static double _stepFor(OilLevel level) => switch (level) {
    OilLevel.low => 0.0,
    OilLevel.home => 3.5,
    OilLevel.extra => 7.5,
  };

  @override
  Widget build(BuildContext context) {
    final calc = _recalculate();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(widget.entry.name),
        const SizedBox(height: 14),
        DishNumbers(
          kcal: calc.kcal,
          proteinG: calc.proteinG,
          carbsG: calc.carbsG,
          fatG: calc.fatG,
        ),
        const SizedBox(height: 14),
        AuraSeg<Meal>(
          expand: true,
          options: {for (final m in Meal.inDayOrder) m: m.label},
          selected: _meal,
          onSelect: (meal) => setState(() => _meal = meal),
        ),
        const SizedBox(height: 10),
        PortionWheelPicker(
          portions: _portions,
          selectedUnit: _unit,
          count: _count,
          onUnitChanged: (p) {
            setState(() {
              _unit = p.unit;
              _count = p.unit == 'g' ? 100 : 1;
            });
          },
          onCountChanged: (next) => setState(() => _count = next),
        ),
        if (_hasCookingOil) ...[
          const _FieldLabel('Oil & butter'),
          OilSelectorBar(
            selected: _oil,
            onChanged: (level) => setState(() => _oil = level),
          ),
        ],
        const SizedBox(height: 16),
        AuraKey(
          'Save changes',
          onPressed: () async {
            await ref
                .read(logRepositoryProvider)
                .updateMealEntry(
                  id: widget.entry.id,
                  meal: _meal,
                  portionUnit: _unit,
                  portionCount: _count,
                  oilLevel: _hasCookingOil ? _oil : null,
                  grams: calc.grams,
                  kcal: calc.kcal,
                  proteinG: calc.proteinG,
                  carbsG: calc.carbsG,
                  fatG: calc.fatG,
                );
            if (context.mounted) closeIfOpen(context);
          },
        ),
        const SizedBox(height: 4),
        AuraKey(
          'Remove entry',
          icon: AuraIcons.trash,
          tone: KeyTone.link,
          onPressed: () async {
            final undo = await ref
                .read(logRepositoryProvider)
                .deleteMealEntry(widget.entry);
            if (context.mounted) closeIfOpen(context, undo);
          },
        ),
      ],
    );
  }
}

/// A food in the logger: tap it for its portions, or + to add it as it
/// starts ([start]: how it was last logged, or its usual portion).
class _FoodRow extends StatelessWidget {
  const _FoodRow({
    required this.food,
    required this.start,
    required this.added,
    required this.onOpen,
    required this.onAdd,
  });

  final FoodItem food;
  final ({String unit, double count, OilLevel oil}) start;

  /// How many times it's been added since the logger opened.
  final int added;
  final VoidCallback onOpen;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final preview = food.calculate(
      unit: start.unit,
      count: start.count,
      oilLevel: food.hasOilChoice ? start.oil : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuraRow(
          leading: IconSquare(
            foodIcon(food.name, unit: food.portions.first.unit),
          ),
          title: food.name,
          maxTitleLines: null,
          subtitle:
              '${portionLabel(start.count, start.unit)} · '
              '${formatDecimal(preview.proteinG, places: 1)} g protein',
          onTap: onOpen,
          trailing: [
            KcalMark(formatWhole(preview.kcal.round())),
            RoundKey(
              added > 0 ? AuraIcons.check : AuraIcons.plus,
              label: 'Add ${food.name}',
              on: added > 0,
              onPressed: onAdd,
            ),
          ],
        ),
        if (added > 0)
          Padding(
            padding: const EdgeInsets.only(left: 60, bottom: 8),
            child: Text(
              added == 1 ? 'Added' : 'Added $added times',
              style: AuraType.body(
                14,
                weight: FontWeight.w600,
                height: 1.2,
                color: AuraColors.volt,
              ),
            ),
          ),
      ],
    );
  }
}

/// What's been added so far, floating over the bottom of the logger: tap to
/// see it, Done to finish.
class _TrayBar extends StatelessWidget {
  const _TrayBar({
    required this.meal,
    required this.tray,
    required this.onOpen,
    required this.onDone,
  });

  final Meal meal;
  final List<_Added> tray;
  final VoidCallback onOpen;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final kcal = tray.fold<double>(0, (sum, a) => sum + a.kcal);
    final protein = tray.fold<double>(0, (sum, a) => sum + a.proteinG);
    final bar = SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
        child: Material(
          color: AuraColors.volt,
          borderRadius: const BorderRadius.all(Radius.circular(34)),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onOpen,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 8, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${tray.length} added to '
                          '${meal.label.toLowerCase()}',
                          style: AuraType.body(
                            16,
                            weight: FontWeight.w600,
                            height: 1.3,
                            color: AuraColors.white,
                          ),
                        ),
                        Text(
                          '${formatWhole(kcal.round())} kcal · '
                          '${formatDecimal(protein, places: 1)} g protein',
                          style: AuraType.body(
                            14,
                            height: 1.3,
                            color: AuraColors.onVolt,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: AuraKey(
                  'Done',
                  tone: KeyTone.white,
                  fill: false,
                  onPressed: onDone,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (motionOff(context)) return bar;
    // Springs up with the first dish.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 420),
      curve: AuraCurves.spring,
      builder: (context, t, child) =>
          Transform.translate(offset: Offset(0, 110 * t), child: child),
      child: bar,
    );
  }
}

/// Everything added while the logger is open, each with a way to take it
/// back off.
class _TraySheet extends StatefulWidget {
  const _TraySheet({
    required this.meal,
    required this.tray,
    required this.onRemove,
    required this.onDone,
  });

  final Meal meal;
  final List<_Added> tray;
  final Future<void> Function(_Added added) onRemove;
  final VoidCallback onDone;

  @override
  State<_TraySheet> createState() => _TraySheetState();
}

class _TraySheetState extends State<_TraySheet> {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHead('Added to ${widget.meal.label.toLowerCase()}'),
      const SizedBox(height: 4),
      if (widget.tray.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Nothing added yet.',
            style: AuraType.body(16, color: AuraColors.soft),
          ),
        ),
      for (final added in widget.tray)
        AuraRow(
          leading: IconSquare(foodIcon(added.name, unit: added.unit)),
          title: added.name,
          subtitle:
              '${formatWhole(added.kcal.round())} kcal · '
              '${formatDecimal(added.proteinG, places: 1)} g protein',
          trailing: [
            IconButton(
              tooltip: 'Remove ${added.name}',
              icon: const AuraIcon(
                AuraIcons.close,
                size: 20,
                color: AuraColors.ink,
              ),
              onPressed: () async {
                await widget.onRemove(added);
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
      const SizedBox(height: 10),
      AuraKey('Done', onPressed: widget.onDone),
    ],
  );
}
