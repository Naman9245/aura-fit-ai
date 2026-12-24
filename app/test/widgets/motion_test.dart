import 'package:aurafit/core/format.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/portion_wheel_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _frame(Widget child, {bool still = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: still),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: child),
  ),
);

/// Something with a state of its own.
class _Once extends StatefulWidget {
  const _Once();

  @override
  State<_Once> createState() => _OnceState();
}

class _OnceState extends State<_Once> {
  @override
  Widget build(BuildContext context) => const Text('Once');
}

void main() {
  testWidgets('numbers count up, and stand still with less motion', (
    tester,
  ) async {
    Widget count(double value, {bool still = false}) => _frame(
      CountUp(value: value, format: (v) => '${v.round()} kcal'),
      still: still,
    );
    await tester.pumpWidget(count(600));
    expect(find.text('0 kcal'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('600 kcal'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('600 kcal'), findsOneWidget);

    // A new value counts on from the last one.
    await tester.pumpWidget(count(700));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('0 kcal'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('700 kcal'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(count(450, still: true));
    expect(find.text('450 kcal'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a number as big as it fits keeps to its room, and grows when a '
      'digit drops off', (tester) async {
    Widget count(double value, {bool still = false}) => _frame(
      FitCountUp(
        value: value,
        format: (v) => formatWhole(v.round()),
        width: 272,
        max: 208,
      ),
      still: still,
    );
    final number = find.byType(Text);
    double size() => tester.widget<Text>(number).style!.fontSize!;

    await tester.pumpWidget(count(1461));
    final small = size();
    // As wide as its room, give or take how a system rounds its letters.
    expect(tester.getSize(number).width, closeTo(272, 0.5));

    // The fourth digit goes just before the end, so it's still growing once
    // it has stopped counting.
    await tester.pumpWidget(count(999));
    var last = small;
    var grewAt999 = 0;
    while (tester.hasRunningAnimations) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getSize(number).width, lessThan(272.1));
      expect((size() - last).abs(), lessThan((208 - small) / 3));
      if (size() != last && find.text('999').evaluate().isNotEmpty) grewAt999++;
      last = size();
    }
    expect(find.text('999'), findsOneWidget);
    expect(size(), 208);
    expect(grewAt999, greaterThan(10));

    // With less motion it's there at once, as big as it ends up.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(count(1461, still: true));
    expect(size(), small);
    await tester.pumpWidget(count(999, still: true));
    expect(find.text('999'), findsOneWidget);
    expect(size(), 208);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('cards rise in once, and taps still reach them', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _frame(
        Entrance(
          index: 2,
          child: Pressable(
            child: TextButton(
              onPressed: () => taps++,
              child: const Text('Tap'),
            ),
          ),
        ),
      ),
    );
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tap'));
    await tester.pumpAndSettle();
    expect(taps, 1);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _frame(const Entrance(index: 2, child: Text('Still')), still: true),
    );
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a card that has arrived is the one that set off', (
    tester,
  ) async {
    // Built afresh, everything in it would arrive and count up once more.
    for (final grow in [false, true]) {
      await tester.pumpWidget(
        _frame(
          Entrance(
            index: 1,
            grow: grow,
            child: Pressable(enabled: !grow, child: const _Once()),
          ),
        ),
      );
      final state = tester.state(find.byType(_Once));
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(_Once)), same(state));
      // A key that can be pressed from now on is the same key too.
      await tester.pumpWidget(
        _frame(
          Entrance(
            index: 1,
            grow: grow,
            child: Pressable(enabled: grow, child: const _Once()),
          ),
        ),
      );
      expect(tester.state(find.byType(_Once)), same(state));
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('amounts read naturally', () {
    // The catalogue's own words, in English anyone knows.
    expect(portionLabel(1, 'katori'), '1 small bowl');
    expect(portionLabel(2, 'katori'), '2 small bowls');
    expect(portionLabel(2, 'piece'), '2 pieces');
    expect(portionLabel(2, 'egg + gravy'), '2 eggs + gravy');
    expect(portionLabel(3, 'potato + gravy'), '3 potatoes + gravy');
    expect(portionLabel(2, 'omelette (2 eggs)'), '2 omelettes (2 eggs)');
    expect(portionLabel(2, 'glass'), '2 glasses');
    expect(portionLabel(1.5, 'medium'), '1.5 medium');
    expect(portionLabel(1, 'medium paratha'), '1 medium paratha');
    expect(portionLabel(2, 'medium paratha'), '2 medium parathas');
    expect(portionLabel(3, 'small roti'), '3 small rotis');
    expect(portionLabel(2, 'fish'), '2 fish');
    expect(portionLabel(2, 'plate (2 idlis)'), '2 plates (2 idlis)');
    expect(portionLabel(2, 'small katori'), '2 mini bowls');
    expect(portionLabel(2, 'katori chopped'), '2 small bowls (chopped)');
    expect(portionLabel(2, 'medium piece + gravy'), '2 medium pieces + gravy');
    expect(portionLabel(2, 'cutting glass'), '2 small glasses');
    expect(portionLabel(2, 'bowl dry'), '2 bowls (dry)');
    expect(portionLabel(2, 'vada pav'), '2 vada pav');
    expect(portionLabel(2, 'bunch'), '2 bunches');
    expect(portionLabel(150, 'g'), '150 g');
  });

  test('a food’s note says small bowl, not katori', () {
    expect(
      noteWords('Potato with 1.5 tsp oil per katori'),
      'Potato with 1.5 tsp oil per small bowl',
    );
    expect(noteWords('1 tsp oil/katori'), '1 tsp oil per small bowl');
    expect(noteWords('A small katori of chutney'), 'A mini bowl of chutney');
  });
}
