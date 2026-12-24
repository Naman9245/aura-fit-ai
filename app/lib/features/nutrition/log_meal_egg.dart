part of 'log_meal_screen.dart';

// The one Egg page: how it was made, how many, and the oil.

/// The door to the Egg page, in search and in the plate's protein row.
class _EggCard extends StatelessWidget {
  const _EggCard({required this.onTap, this.way});

  /// The way that was asked for: "boiled egg".
  final EggWay? way;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _DoorCard(
    icon: way == null ? AuraIcons.egg : _eggIcon(way!),
    title: way?.title ?? 'Egg',
    line: switch (way) {
      null => 'Boiled, omelette, curry, bhurji or fried',
      EggWay.boiled => 'Pick how many eggs',
      EggWay.omelette => 'Plain or masala, how many eggs, and the oil',
      EggWay.curry => 'Pick how many eggs were in it',
      EggWay.bhurji || EggWay.fried => 'Pick how many eggs, and the oil',
    },
    onTap: onTap,
  );
}

AuraIcons _eggIcon(EggWay way) => switch (way) {
  EggWay.boiled => AuraIcons.eggCut,
  EggWay.omelette => AuraIcons.omelette,
  EggWay.curry => AuraIcons.eggCurry,
  EggWay.bhurji => AuraIcons.scramble,
  EggWay.fried => AuraIcons.eggFried,
};

/// One page for every egg. It opens on what was asked for, and as the last
/// one was had.
class _EggSheet extends ConsumerStatefulWidget {
  const _EggSheet({required this.meal, required this.day, EggAsk? ask})
    : ask = ask ?? const EggAsk();

  final Meal meal;
  final DateTime day;
  final EggAsk ask;

  @override
  ConsumerState<_EggSheet> createState() => _EggSheetState();
}

class _EggSheetState extends ConsumerState<_EggSheet> {
  late var _choice = EggChoice.start(widget.ask);
  var _touched = false;

  /// Egg whites, and what else went into an omelette, are on show.
  late var _more = _needsMore(_choice);

  static bool _needsMore(EggChoice choice) =>
      choice.countedWhites > 0 || _extras(choice).isNotEmpty;

  @override
  void initState() {
    super.initState();
    unawaited(_startFromLast());
  }

  Future<void> _startFromLast() async {
    final newest = await ref
        .read(logRepositoryProvider)
        .newestOf(foodIds: eggPageFoods, prefix: OmeletteBuild.prefix);
    if (!mounted || _touched) return;
    setState(() {
      _choice = EggChoice.start(widget.ask, newest);
      _more = _needsMore(_choice);
    });
  }

  /// What went into an omelette besides what makes it a masala one.
  static Set<AddIn> _extras(EggChoice choice) =>
      choice.addIns.difference(AddIn.masala);

  /// Changes it from how it is now, so quick taps all count.
  void _update(EggChoice Function(EggChoice) change) => setState(() {
    _touched = true;
    _choice = change(_choice);
    // Whites set for a boiled egg can leave a curry with nothing in it.
    if (!_choice.valid) _choice = _choice.copyWith(eggs: 1);
  });

  void _pick(EggWay way) {
    if (way == _choice.way) return;
    unawaited(HapticFeedback.selectionClick());
    _update((c) => c.copyWith(way: way));
  }

  void _toggle(AddIn addIn) => _update(
    (c) => c.copyWith(
      addIns: c.addIns.contains(addIn)
          ? ({...c.addIns}..remove(addIn))
          : {...c.addIns, addIn},
    ),
  );

  @override
  Widget build(BuildContext context) {
    final foods = ref.watch(foodsByIdProvider).value;
    final c = _choice;
    final nutrients = foods == null ? null : c.nutrients(foods);
    return _BuilderFrame(
      title: 'Egg',
      nutrients: nutrients,
      choices: [
        const _FieldLabel('How was it made?'),
        _EggTiles(selected: c.way, onPick: _pick),
        const SizedBox(height: 10),
        _Stepper(
          label: c.way == EggWay.curry ? 'Eggs in the curry' : 'How many eggs?',
          value: '${c.eggs}',
          lessTip: 'Fewer eggs',
          moreTip: 'More eggs',
          onLess: c.eggs > c.fewestEggs
              ? () => _update((c) => c.copyWith(eggs: c.eggs - 1))
              : null,
          onMore: c.eggs < EggChoice.maxEggs
              ? () => _update((c) => c.copyWith(eggs: c.eggs + 1))
              : null,
        ),
        // The sheet grows and shrinks with what there is to pick.
        if (motionOff(context))
          _wayChoices(c)
        else
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _wayChoices(c),
          ),
        if (c.way.takesWhites) ..._moreChoices(c),
      ],
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            c.sentence,
            textAlign: TextAlign.center,
            style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
          ),
          const SizedBox(height: 10),
          AuraKey(
            'Add to ${widget.meal.label.toLowerCase()}',
            onPressed: nutrients == null
                ? null
                : () => Navigator.of(
                    context,
                  ).pop(c.entries(foods!, meal: widget.meal, day: widget.day)),
          ),
        ],
      ),
    );
  }

  /// What only some ways ask: plain or masala, and the oil.
  Widget _wayChoices(EggChoice c) {
    final soft = AuraType.body(14, height: 1.35, color: AuraColors.soft);
    final oil = OilSelectorBar(
      selected: c.oil,
      onChanged: (oil) => _update((c) => c.copyWith(oil: oil)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (c.way) {
        EggWay.boiled => const [],
        EggWay.omelette => [
          const SizedBox(height: 8),
          AuraSeg<bool>(
            expand: true,
            options: const {false: 'Plain', true: 'Masala'},
            selected: c.isMasala,
            onSelect: (masala) => _update(
              (c) => c.copyWith(
                addIns: masala ? {...AddIn.masala, ..._extras(c)} : _extras(c),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            c.isMasala
                ? 'With onion, tomato, green chilli and coriander.'
                : 'Just egg and salt.',
            style: soft,
          ),
          _FatPicker(
            fat: c.fat,
            tsp: c.tsp,
            onFat: (fat) => _update((c) => c.copyWith(fat: fat)),
            onTsp: (tsp) => _update((c) => c.copyWith(tsp: tsp)),
          ),
        ],
        EggWay.curry => [
          Text(
            'Each egg counts with about 3 tablespoons of gravy.',
            style: soft,
          ),
          const _FieldLabel('Oil'),
          oil,
        ],
        EggWay.bhurji => [
          Text('Scrambled with onion, tomato and spices.', style: soft),
          const _FieldLabel('Oil'),
          oil,
        ],
        EggWay.fried => [const _FieldLabel('Oil'), oil],
      },
    );
  }

  /// Egg whites, and cheese and the like in an omelette: a tap away, since
  /// most eggs need neither.
  List<Widget> _moreChoices(EggChoice c) => [
    if (!_more)
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 48),
            textStyle: AuraType.body(
              14.5,
              weight: FontWeight.w600,
              height: 1.25,
            ),
          ),
          onPressed: () => setState(() => _more = true),
          child: Text(
            c.way == EggWay.boiled
                ? 'Add egg whites'
                : 'Add egg whites, cheese and more',
          ),
        ),
      )
    else ...[
      _Stepper(
        label: 'Egg whites',
        value: '${c.whites}',
        lessTip: 'Fewer egg whites',
        moreTip: 'More egg whites',
        onLess: c.whites > 0
            ? () => _update((c) => c.copyWith(whites: c.whites - 1))
            : null,
        onMore: c.whites < EggChoice.maxWhites
            ? () => _update((c) => c.copyWith(whites: c.whites + 1))
            : null,
      ),
      if (c.way == EggWay.omelette) ...[
        const _FieldLabel('Anything else in it?'),
        Wrap(
          spacing: 8,
          children: [
            for (final addIn in AddIn.values)
              if (!AddIn.masala.contains(addIn))
                AuraChip(
                  addIn.label,
                  selected: c.addIns.contains(addIn),
                  onTap: () => _toggle(addIn),
                ),
          ],
        ),
      ],
    ],
  ];
}

/// The ways an egg is made, each a small picture to tap: five in a row, or
/// three when the words are large.
class _EggTiles extends StatelessWidget {
  const _EggTiles({required this.selected, required this.onPick});

  final EggWay selected;
  final ValueChanged<EggWay> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 8.0;
      final large = MediaQuery.textScalerOf(context).scale(14) > 16.5;
      final across = large || box.maxWidth < 300 ? 3 : EggWay.values.length;
      final width = (box.maxWidth - gap * (across - 1)) / across;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final way in EggWay.values)
            SizedBox(
              // A hair under, so rounding never pushes the last one down.
              width: width - 0.01,
              child: _EggTile(
                way: way,
                selected: way == selected,
                onTap: () => onPick(way),
              ),
            ),
        ],
      );
    },
  );
}

class _EggTile extends StatelessWidget {
  const _EggTile({
    required this.way,
    required this.selected,
    required this.onTap,
  });

  final EggWay way;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final still = motionOff(context);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: way.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: still ? Duration.zero : const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: selected ? AuraColors.volt : AuraColors.ice,
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
            child: Column(
              children: [
                AuraIcon(
                  _eggIcon(way),
                  size: 32,
                  color: selected ? AuraColors.white : AuraColors.volt,
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    way.label,
                    maxLines: 1,
                    style: AuraType.body(
                      14,
                      weight: FontWeight.w600,
                      height: 1.25,
                      color: selected ? AuraColors.white : AuraColors.ink,
                    ),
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
