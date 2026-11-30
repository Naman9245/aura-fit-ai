import 'package:aurafit/features/opening/goo.dart';
import 'package:aurafit/features/opening/opening.dart';
import 'package:aurafit/features/opening/opening_timeline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _opening() => find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is OpeningPainter,
);

/// Stands in for the app: it counts taps, so a tap that reaches it shows.
class _App extends StatefulWidget {
  const _App();

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => taps++),
    child: Center(child: Text('the app, $taps taps')),
  );
}

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  OpeningCut cut = OpeningCut.quick,
  bool disableAnimations = false,
}) async {
  if (disableAnimations) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        builder: (context, app) => OpeningOverlay(cut: cut, child: app!),
        home: const _App(),
      ),
    ),
  );
  return container;
}

void main() {
  group('goo between two circles', () {
    test('joins circles that are close, at their waist', () {
      final neck = gooBridge(const Offset(0, 0), 10, const Offset(24, 0), 10)!;
      expect(neck.contains(const Offset(12, 0)), isTrue);
      // Pulled in at the waist: narrower than the circles.
      expect(neck.contains(const Offset(12, 9)), isFalse);
      expect(neck.getBounds().left, greaterThanOrEqualTo(-0.01));
      expect(neck.getBounds().right, lessThanOrEqualTo(24.01));
    });

    test('lets go of circles too far apart, or with no stick left', () {
      expect(gooBridge(Offset.zero, 10, const Offset(60, 0), 10), isNull);
      expect(
        gooBridge(Offset.zero, 10, const Offset(24, 0), 10, stick: 0),
        isNull,
      );
    });

    test('a weaker stick makes a thinner neck', () {
      double waist(double stick) {
        final neck = gooBridge(
          Offset.zero,
          10,
          const Offset(26, 0),
          10,
          stick: stick,
        )!;
        var y = 0.0;
        while (neck.contains(Offset(13, y + 0.1))) {
          y += 0.1;
        }
        return y;
      }

      expect(waist(0.3), lessThan(waist(1)));
    });

    test('adds nothing for a circle inside another', () {
      expect(gooBridge(Offset.zero, 30, const Offset(5, 0), 10), isNull);
    });
  });

  group('the opening, moment by moment', () {
    const dot = 10.0;

    for (final cut in OpeningCut.values) {
      test(
        '${cut.name}: starts as one dot in the middle and ends in the app',
        () {
          final start = openingFrame(cut, 0, dot: dot);
          for (final blob in start.blobs) {
            expect(blob.at, openingCentre);
            expect(blob.radius, closeTo(dot, 1e-9));
            expect(blob.fill, 1);
          }
          expect(start.colour, 0);
          expect(start.reveal, 0);
          expect(openingFrame(cut, cut.seconds, dot: dot).done, isTrue);
          expect(openingFrame(cut, cut.seconds - 0.05, dot: dot).done, isFalse);
        },
      );
    }

    test('full: splits into three goo arms, then sketches Josh', () {
      final split = openingFrame(OpeningCut.full, 0.65, dot: dot);
      final arms = {for (final blob in split.blobs) blob.at}
        ..remove(openingCentre);
      expect(arms, hasLength(3));
      // The arms hang off the middle.
      expect(split.links.skip(5), everyElement(1));

      final sketch = openingFrame(OpeningCut.full, 1.5, dot: dot);
      for (final part in JoshPart.values) {
        final blob = sketch.blobs[part.index];
        expect((blob.at - part.at).distance, lessThan(1e-9));
        expect(blob.radius, closeTo(part.radius, 1e-9));
        expect(blob.fill, lessThan(0.2));
        expect(blob.outline, greaterThan(0.5));
      }
      expect(sketch.links, everyElement(0));
      expect(sketch.guides, greaterThan(0.9));
      expect(openingFrame(OpeningCut.full, 1.6, dot: dot).guides, 1);
    });

    test('full: fills in as one shape, colours him in and names him', () {
      final built = openingFrame(OpeningCut.full, 2.06, dot: dot);
      for (final blob in built.blobs) {
        expect(blob.fill, closeTo(1, 0.01));
        expect(blob.outline, closeTo(0, 0.01));
      }
      expect(built.links.take(5), everyElement(closeTo(1, 0.01)));
      expect(built.links.skip(5), everyElement(0));
      expect(built.arms, closeTo(1, 0.01));

      final named = openingFrame(OpeningCut.full, 2.7, dot: dot);
      expect(named.colour, 1);
      expect(named.name, 1);
      expect(named.joshSeconds, greaterThan(0));
      expect(named.shrink, 0);

      final gone = openingFrame(OpeningCut.full, 3.25, dot: dot);
      expect(gone.shrink, 1);
      expect(gone.name, 0);
    });

    test('quick: Josh in colour well inside a second', () {
      final frame = openingFrame(OpeningCut.quick, 0.7, dot: dot);
      expect(frame.colour, 1);
      for (final part in JoshPart.values) {
        expect((frame.blobs[part.index].at - part.at).distance, lessThan(1e-9));
      }
      expect(OpeningCut.quick.seconds, lessThan(1.5));
    });
  });

  group('which opening plays', () {
    test('the full one on the first open of a day, the quick one after', () {
      final morning = DateTime(2026, 12, 1, 7, 30);
      expect(openingCutFor(morning, lastFullDay: null), OpeningCut.full);
      expect(
        openingCutFor(morning, lastFullDay: '2026-11-30'),
        OpeningCut.full,
      );
      expect(
        openingCutFor(DateTime(2026, 12, 1, 22), lastFullDay: '2026-12-01'),
        OpeningCut.quick,
      );
    });
  });

  group('playing over the app', () {
    testWidgets('plays, then leaves the app as it was', (tester) async {
      await _pump(tester);
      final app = tester.state<_AppState>(find.byType(_App));
      expect(_opening(), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump();
      expect(_opening(), findsNothing);
      // The same app, never rebuilt from scratch.
      expect(tester.state<_AppState>(find.byType(_App)), same(app));
      await tester.tap(find.byType(_App));
      await tester.pump();
      expect(find.text('the app, 1 taps'), findsOneWidget);
    });

    testWidgets('a tap skips it without reaching the app', (tester) async {
      await _pump(tester, cut: OpeningCut.full);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tapAt(const Offset(20, 20));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(_opening(), findsNothing);
      expect(find.text('the app, 0 taps'), findsOneWidget);
    });

    testWidgets('the home-screen widget skips it', (tester) async {
      final container = await _pump(tester, cut: OpeningCut.full);
      await tester.pump(const Duration(milliseconds: 300));
      container.read(openingSkipProvider.notifier).now();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      expect(_opening(), findsNothing);
    });

    testWidgets('doesn\'t play when the phone removes animations', (
      tester,
    ) async {
      await _pump(tester, cut: OpeningCut.full, disableAnimations: true);
      expect(_opening(), findsNothing);
      expect(find.text('the app, 0 taps'), findsOneWidget);
    });

    testWidgets('tells a screen reader what\'s happening', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      expect(find.bySemanticsLabel('AURA FIT AI is opening'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('the app')), findsNothing);
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('the app')), findsOneWidget);
      semantics.dispose();
    });
  });
}
