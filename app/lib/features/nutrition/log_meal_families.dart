part of 'log_meal_screen.dart';

// Eggs, chicken and paneer in the logger: one card each in search and in
// the thali's protein row, a sheet with every way they come, and building
// an omelette, chicken or paneer from what went in.

extension on FoodFamily {
  Color get colour => switch (this) {
    FoodFamily.eggs => AuraColors.yellow,
    FoodFamily.chicken => AuraColors.sky,
    FoodFamily.paneer => AuraColors.mint,
  };

  IconData get icon => switch (this) {
    FoodFamily.eggs => Icons.egg_outlined,
    FoodFamily.chicken => Icons.kebab_dining_outlined,
    FoodFamily.paneer => Icons.grid_view_rounded,
  };
}

/// The door to a family: "Eggs · 16 ways · or build your omelette".
class _FamilyCard extends StatelessWidget {
  const _FamilyCard({required this.family, required this.onTap});

  final FoodFamily family;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final line =
        '${family.ways} ways · or ${family.builder.title.toLowerCase()}';
    return BrightCard(
      color: family.colour,
      radius: 20,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: onTap,
      child: Semantics(
        button: true,
        label: '${family.label}: $line',
        excludeSemantics: true,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: Color(0x1F17151F),
                borderRadius: BorderRadius.all(Radius.circular(14)),
              ),
              child: Icon(family.icon, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    family.label,
                    style: text.titleMedium?.copyWith(
                      color: AuraColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    line,
                    style: text.bodySmall?.copyWith(color: AuraColors.ink),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}

/// Every way a family comes, under headings, with building your own first.
/// The logger stays open behind it: what's added here joins the meal.
class _FamilySheet extends StatefulWidget {
  const _FamilySheet({
    required this.family,
    required this.foods,
    required this.rowFor,
    required this.onBuild,
    required this.built,
  });

  final FoodFamily family;
  final Map<String, FoodItem> foods;

  /// [food]'s row; [refresh] redraws the sheet once it's been added.
  final Widget Function(FoodItem food, VoidCallback refresh) rowFor;
  final Future<void> Function() onBuild;

  /// How many built dishes are in the meal so far.
  final int Function() built;

  @override
  State<_FamilySheet> createState() => _FamilySheetState();
}

class _FamilySheetState extends State<_FamilySheet> {
  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final family = widget.family;
    final built = widget.built();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(family.label.toUpperCase(), style: AuraType.display(30)),
            Text(
              '${family.ways} ways, or build your own from what went in',
              style: text.bodyMedium?.copyWith(color: AuraColors.muted),
            ),
            const SizedBox(height: 14),
            BrightCard(
              color: family.colour,
              radius: 20,
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              onTap: () async {
                await widget.onBuild();
                _refresh();
              },
              child: Row(
                children: [
                  const Icon(Icons.tune_rounded, size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          family.builder.title,
                          style: text.titleMedium?.copyWith(
                            color: AuraColors.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          family.builder.line,
                          style: text.bodySmall?.copyWith(
                            color: AuraColors.ink,
                          ),
                        ),
                        if (built > 0) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(Icons.check_rounded, size: 16),
                              const SizedBox(width: 4),
                              Text(
                                built == 1 ? 'Added' : 'Added $built',
                                style: text.labelMedium?.copyWith(
                                  color: AuraColors.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
            for (final group in family.groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                child: Text(
                  group.title.toUpperCase(),
                  style: AuraType.kicker(color: AuraColors.mint),
                ),
              ),
              for (final number in group.foods)
                if (widget.foods[foodIdFor(number)] case final food?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: widget.rowFor(food, _refresh),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A number with − and + either side: "2" whole eggs.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.lessTip,
    required this.moreTip,
    required this.onLess,
    required this.onMore,
  });

  final String label;
  final String value;
  final String lessTip;
  final String moreTip;

  /// Null at the lowest.
  final VoidCallback? onLess;

  /// Null at the highest.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(child: Text(label, style: text.titleSmall)),
        IconButton.outlined(
          tooltip: lessTip,
          onPressed: onLess,
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(
          width: 76,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: AuraType.display(24),
          ),
        ),
        IconButton.outlined(
          tooltip: moreTip,
          onPressed: onMore,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}

/// What it's cooked in, and how many teaspoons.
class _FatPicker extends StatelessWidget {
  const _FatPicker({
    required this.fat,
    required this.tsp,
    required this.onFat,
    required this.onTsp,
  });

  final CookingFat fat;
  final double tsp;
  final ValueChanged<CookingFat> onFat;
  final ValueChanged<double> onTsp;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('COOKED IN', style: AuraType.kicker(color: AuraColors.muted)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in CookingFat.values)
              ChoiceChip(
                backgroundColor: AuraColors.surfaceStrong,
                label: Text(option.label),
                selected: option == fat,
                onSelected: (_) => onFat(option),
              ),
          ],
        ),
        if (fat != CookingFat.none) ...[
          const SizedBox(height: 6),
          _Stepper(
            label: 'Teaspoons of ${fat.word}',
            value: '${_tspLabel(tsp)} tsp',
            lessTip: 'Less ${fat.word}',
            moreTip: 'More ${fat.word}',
            onLess: tsp > 0.5 ? () => onTsp(tsp - 0.5) : null,
            onMore: tsp < 4 ? () => onTsp(tsp + 0.5) : null,
          ),
        ],
      ],
    );
  }
}

String _tspLabel(double tsp) => tsp == tsp.roundToDouble()
    ? tsp.round().toString()
    : tsp.toStringAsFixed(1);

/// The macro tiles, the name it'll be saved under, and Add.
class _BuiltFooter extends StatelessWidget {
  const _BuiltFooter({
    required this.dish,
    required this.meal,
    required this.saving,
    required this.onAdd,
  });

  final BuiltDish? dish;
  final Meal meal;
  final bool saving;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dish = this.dish;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dish != null) ...[
          Text(
            'Saved as "${dish.name}"',
            style: text.bodySmall?.copyWith(color: AuraColors.muted),
          ),
          const SizedBox(height: 10),
        ],
        FilledButton(
          onPressed: dish == null || saving ? null : onAdd,
          child: Text('Add to ${meal.label.toLowerCase()}'),
        ),
      ],
    );
  }
}

/// Logs [dish], and closes [context]'s sheet with it.
Future<void> _logBuilt(
  BuildContext context,
  WidgetRef ref,
  BuiltDish dish, {
  required Meal meal,
  required DateTime day,
}) async {
  final nav = Navigator.of(context);
  final undo = await ref
      .read(logRepositoryProvider)
      .logEntry(dish.entry(meal: meal, day: day));
  if (!context.mounted) return;
  nav.pop(
    _Added(
      foodId: null,
      name: dish.name,
      kcal: dish.nutrients.kcal,
      proteinG: dish.nutrients.proteinG,
      undo: undo,
    ),
  );
}

/// An omelette from its eggs and whites, what went in, and the fat. It
/// starts from the last one made.
class _OmeletteSheet extends ConsumerStatefulWidget {
  const _OmeletteSheet({required this.meal, required this.day});

  final Meal meal;
  final DateTime day;

  @override
  ConsumerState<_OmeletteSheet> createState() => _OmeletteSheetState();
}

class _OmeletteSheetState extends ConsumerState<_OmeletteSheet> {
  var _build = const OmeletteBuild();
  var _touched = false;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_startFromLast());
  }

  Future<void> _startFromLast() async {
    final name = await ref.read(logRepositoryProvider).lastBuiltName([
      OmeletteBuild.prefix,
    ]);
    final last = name == null ? null : OmeletteBuild.parse(name);
    if (last != null && mounted && !_touched) setState(() => _build = last);
  }

  /// Changes the omelette from how it is now, so quick taps all count.
  void _update(OmeletteBuild Function(OmeletteBuild) change) => setState(() {
    _touched = true;
    _build = change(_build);
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final foods = ref.watch(foodsByIdProvider).value;
    final dish = foods == null ? null : _build.build(foods);
    final b = _build;
    return _BuilderFrame(
      title: 'BUILD YOUR OMELETTE',
      dish: dish,
      choices: [
        Text('EGGS', style: AuraType.kicker(color: AuraColors.muted)),
        _Stepper(
          label: 'Whole eggs',
          value: '${b.eggs}',
          lessTip: 'Fewer whole eggs',
          moreTip: 'More whole eggs',
          onLess: b.eggs > 0
              ? () => _update((b) => b.copyWith(eggs: b.eggs - 1))
              : null,
          onMore: b.eggs < OmeletteBuild.maxEggs
              ? () => _update((b) => b.copyWith(eggs: b.eggs + 1))
              : null,
        ),
        _Stepper(
          label: 'Egg whites',
          value: '${b.whites}',
          lessTip: 'Fewer egg whites',
          moreTip: 'More egg whites',
          onLess: b.whites > 0
              ? () => _update((b) => b.copyWith(whites: b.whites - 1))
              : null,
          onMore: b.whites < OmeletteBuild.maxWhites
              ? () => _update((b) => b.copyWith(whites: b.whites + 1))
              : null,
        ),
        if (!b.valid)
          Text(
            'Add at least an egg or a white.',
            style: text.bodySmall?.copyWith(color: AuraColors.accentSoft),
          ),
        const SizedBox(height: 14),
        Text('WHAT WENT IN?', style: AuraType.kicker(color: AuraColors.muted)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final addIn in AddIn.values)
              FilterChip(
                backgroundColor: AuraColors.surfaceStrong,
                label: Text(addIn.label),
                selected: b.addIns.contains(addIn),
                onSelected: (on) => _update(
                  (b) => b.copyWith(
                    addIns: on
                        ? {...b.addIns, addIn}
                        : ({...b.addIns}..remove(addIn)),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          b.addIns.isEmpty
              ? 'Nothing chosen: a plain omelette, just egg and salt.'
              : 'Each vegetable is about 2 tablespoons; cheese is a slice, '
                    'paneer 2 cubes, milk 2 tablespoons.',
          style: text.bodySmall?.copyWith(color: AuraColors.muted),
        ),
        const SizedBox(height: 14),
        _FatPicker(
          fat: b.fat,
          tsp: b.tsp,
          onFat: (fat) => _update((b) => b.copyWith(fat: fat)),
          onTsp: (tsp) => _update((b) => b.copyWith(tsp: tsp)),
        ),
      ],
      footer: _BuiltFooter(
        dish: dish,
        meal: widget.meal,
        saving: _saving,
        onAdd: () {
          if (dish == null) return;
          setState(() => _saving = true);
          unawaited(
            _logBuilt(context, ref, dish, meal: widget.meal, day: widget.day),
          );
        },
      ),
    );
  }
}

/// Chicken or paneer by weight and the fat it was cooked in. It starts from
/// the last one made.
class _CutSheet extends ConsumerStatefulWidget {
  const _CutSheet({required this.cuts, required this.meal, required this.day});

  /// Breast and thigh, or regular and low-fat paneer.
  final List<Cut> cuts;
  final Meal meal;
  final DateTime day;

  @override
  ConsumerState<_CutSheet> createState() => _CutSheetState();
}

class _CutSheetState extends ConsumerState<_CutSheet> {
  late CutBuild _build;
  var _touched = false;
  var _saving = false;

  bool get _chicken => widget.cuts.first.isChicken;

  @override
  void initState() {
    super.initState();
    _build = _chicken
        ? CutBuild(cut: widget.cuts.first, grams: 150)
        : CutBuild(cut: widget.cuts.first, grams: 100, fat: CookingFat.none);
    unawaited(_startFromLast());
  }

  Future<void> _startFromLast() async {
    final name = await ref
        .read(logRepositoryProvider)
        .lastBuiltName(CutBuild.prefixesFor(widget.cuts));
    final last = name == null ? null : CutBuild.parse(name);
    if (last != null &&
        widget.cuts.contains(last.cut) &&
        mounted &&
        !_touched) {
      setState(() => _build = last);
    }
  }

  /// Changes it from how it is now, so quick taps all count.
  void _update(CutBuild Function(CutBuild) change) => setState(() {
    _touched = true;
    _build = change(_build);
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final foods = ref.watch(foodsByIdProvider).value;
    final dish = foods == null ? null : _build.build(foods);
    final b = _build;
    final step = CutBuild.step;
    return _BuilderFrame(
      title: _chicken ? 'BUILD YOUR CHICKEN' : 'BUILD YOUR PANEER',
      dish: dish,
      choices: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final cut in widget.cuts)
              ChoiceChip(
                backgroundColor: AuraColors.surfaceStrong,
                label: Text(cut.label),
                selected: cut == b.cut,
                onSelected: (_) => _update((b) => b.copyWith(cut: cut)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_chicken) ...[
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('Cooked weight')),
              ButtonSegment(value: true, label: Text('Raw weight')),
            ],
            selected: {b.raw},
            onSelectionChanged: (choice) =>
                _update((b) => b.copyWith(raw: choice.first)),
          ),
          const SizedBox(height: 4),
        ],
        _Stepper(
          label: 'Weight',
          value: '${b.grams.round()} g',
          lessTip: 'Less ${_chicken ? 'chicken' : 'paneer'}',
          moreTip: 'More ${_chicken ? 'chicken' : 'paneer'}',
          onLess: b.grams > CutBuild.minGrams
              ? () => _update((b) => b.copyWith(grams: b.grams - step))
              : null,
          onMore: b.grams < CutBuild.maxGrams
              ? () => _update((b) => b.copyWith(grams: b.grams + step))
              : null,
        ),
        Text(
          _chicken
              ? (b.raw
                    ? 'As weighed before cooking: it comes to about '
                          '${b.plateGrams.round()} g cooked.'
                    : 'As it is on the plate. Weighed it raw? Switch to raw '
                          'weight: chicken loses about a quarter in the pan.')
              : 'About ${(b.grams / 15).round()} cubes.',
          style: text.bodySmall?.copyWith(color: AuraColors.muted),
        ),
        const SizedBox(height: 14),
        _FatPicker(
          fat: b.fat,
          tsp: b.tsp,
          onFat: (fat) => _update((b) => b.copyWith(fat: fat)),
          onTsp: (tsp) => _update((b) => b.copyWith(tsp: tsp)),
        ),
      ],
      footer: _BuiltFooter(
        dish: dish,
        meal: widget.meal,
        saving: _saving,
        onAdd: () {
          if (dish == null) return;
          setState(() => _saving = true);
          unawaited(
            _logBuilt(context, ref, dish, meal: widget.meal, day: widget.day),
          );
        },
      ),
    );
  }
}

/// A builder's sheet: its title, the live numbers, its choices, and the
/// footer with Add.
class _BuilderFrame extends StatelessWidget {
  const _BuilderFrame({
    required this.title,
    required this.dish,
    required this.choices,
    required this.footer,
  });

  final String title;
  final BuiltDish? dish;
  final List<Widget> choices;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final nutrients = dish?.nutrients;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: AuraType.display(28)),
              const SizedBox(height: 10),
              MacroTiles(
                kcal: nutrients?.kcal ?? 0,
                proteinG: nutrients?.proteinG ?? 0,
                carbsG: nutrients?.carbsG ?? 0,
                fatG: nutrients?.fatG ?? 0,
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: choices,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              footer,
            ],
          ),
        ),
      ),
    );
  }
}
