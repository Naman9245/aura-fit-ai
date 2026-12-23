part of 'log_meal_screen.dart';

// Eggs, chicken and paneer in the logger: one card each in search and in
// the plate's protein row, a sheet with every way they come, and building
// an omelette, chicken or paneer from what went in.

extension on FoodFamily {
  AuraIcons get icon => switch (this) {
    FoodFamily.eggs => AuraIcons.egg,
    FoodFamily.chicken || FoodFamily.paneer => AuraIcons.food,
  };
}

/// A blue door to somewhere further: a white square, what's behind it, and
/// an arrow.
class _DoorCard extends StatelessWidget {
  const _DoorCard({
    required this.icon,
    required this.title,
    required this.line,
    required this.onTap,
    this.note,
  });

  final AuraIcons icon;
  final String title;
  final String line;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AuraCard(
    radius: 24,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
    onTap: onTap,
    label: '$title: $line${note == null ? '' : '. $note'}',
    child: ExcludeSemantics(
      child: AuraRow(
        leading: IconSquare(icon, color: AuraColors.white),
        title: title,
        subtitle: line,
        trailing: [
          if (note != null)
            Text(
              note!,
              style: AuraType.body(
                14,
                weight: FontWeight.w600,
                height: 1.2,
                color: AuraColors.volt,
              ),
            ),
          const AuraIcon(AuraIcons.right, size: 20),
        ],
      ),
    ),
  );
}

/// The door to a family: "Eggs · 16 ways · or build your omelette".
class _FamilyCard extends StatelessWidget {
  const _FamilyCard({required this.family, required this.onTap});

  final FoodFamily family;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _DoorCard(
    icon: family.icon,
    title: family.label,
    line: '${family.ways} ways · or ${family.builder.title.toLowerCase()}',
    onTap: onTap,
  );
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
    final family = widget.family;
    final built = widget.built();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(family.label),
        const SizedBox(height: 3),
        Text(
          '${family.ways} ways, or build your own from what went in.',
          style: AuraType.body(16, color: AuraColors.soft),
        ),
        const SizedBox(height: 12),
        _DoorCard(
          icon: AuraIcons.sliders,
          title: family.builder.title,
          line: family.builder.line,
          note: built == 0
              ? null
              : built == 1
              ? 'Added'
              : 'Added $built',
          onTap: () async {
            await widget.onBuild();
            _refresh();
          },
        ),
        for (final group in family.groups) ...[
          _FieldLabel(group.title),
          for (final (i, number) in group.foods.indexed)
            if (widget.foods[foodIdFor(number)] case final food?) ...[
              if (i > 0) const Divider(),
              widget.rowFor(food, _refresh),
            ],
        ],
      ],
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.titleMedium),
        ),
        StepKeys(
          value: value,
          less: lessTip,
          more: moreTip,
          onLess: onLess,
          onMore: onMore,
          color: AuraColors.ice,
          child: SizedBox(
            width: 64,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: AuraType.tall(24, color: AuraColors.ink, height: 1.1),
              ),
            ),
          ),
        ),
      ],
    ),
  );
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _FieldLabel('Cooked in'),
      Wrap(
        spacing: 8,
        children: [
          for (final option in CookingFat.values)
            AuraChip(
              option.label,
              selected: option == fat,
              onTap: () => onFat(option),
            ),
        ],
      ),
      if (fat != CookingFat.none)
        _Stepper(
          label: 'Teaspoons of ${fat.word}',
          value: '${_tspLabel(tsp)} tsp',
          lessTip: 'Less ${fat.word}',
          moreTip: 'More ${fat.word}',
          onLess: tsp > 0.5 ? () => onTsp(tsp - 0.5) : null,
          onMore: tsp < 4 ? () => onTsp(tsp + 0.5) : null,
        ),
    ],
  );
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
    final dish = this.dish;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dish != null) ...[
          Text(
            'Saved as “${dish.name}”',
            textAlign: TextAlign.center,
            style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
          ),
          const SizedBox(height: 10),
        ],
        AuraKey(
          'Add to ${meal.label.toLowerCase()}',
          onPressed: dish == null || saving ? null : onAdd,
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
    final foods = ref.watch(foodsByIdProvider).value;
    final dish = foods == null ? null : _build.build(foods);
    final b = _build;
    final soft = AuraType.body(14, height: 1.35, color: AuraColors.soft);
    return _BuilderFrame(
      title: 'Build your omelette',
      dish: dish,
      choices: [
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
            style: soft.copyWith(color: AuraColors.amber),
          ),
        const _FieldLabel('What went in?'),
        Wrap(
          spacing: 8,
          children: [
            for (final addIn in AddIn.values)
              AuraChip(
                addIn.label,
                selected: b.addIns.contains(addIn),
                onTap: () => _update(
                  (b) => b.copyWith(
                    addIns: b.addIns.contains(addIn)
                        ? ({...b.addIns}..remove(addIn))
                        : {...b.addIns, addIn},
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
          style: soft,
        ),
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
    final foods = ref.watch(foodsByIdProvider).value;
    final dish = foods == null ? null : _build.build(foods);
    final b = _build;
    final step = CutBuild.step;
    return _BuilderFrame(
      title: _chicken ? 'Build your chicken' : 'Build your paneer',
      dish: dish,
      choices: [
        Wrap(
          spacing: 8,
          children: [
            for (final cut in widget.cuts)
              AuraChip(
                cut.label,
                selected: cut == b.cut,
                onTap: () => _update((b) => b.copyWith(cut: cut)),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (_chicken) ...[
          AuraSeg<bool>(
            expand: true,
            options: const {false: 'Cooked weight', true: 'Raw weight'},
            selected: b.raw,
            onSelect: (raw) => _update((b) => b.copyWith(raw: raw)),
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
          style: AuraType.body(14, height: 1.35, color: AuraColors.soft),
        ),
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(title),
        const SizedBox(height: 14),
        DishNumbers(
          kcal: nutrients?.kcal ?? 0,
          proteinG: nutrients?.proteinG ?? 0,
          carbsG: nutrients?.carbsG ?? 0,
          fatG: nutrients?.fatG ?? 0,
        ),
        const SizedBox(height: 10),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: choices,
            ),
          ),
        ),
        const SizedBox(height: 14),
        footer,
      ],
    );
  }
}
