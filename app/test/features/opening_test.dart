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

/// Plays the opening frame by frame, as a phone would at 60 a second.
Future<void> _playThrough(WidgetTester tester, OpeningCut cut) async {
  final frames = (cut.seconds * 60).ceil() + 2;
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(microseconds: 16667));
  }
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

  group('the logo', () {
    test('each inner dot holds the three outer dots in front of it', () {
      List<int> held(int j, double shift) => [
        for (var k = 0; k < 9; k++)
          if (OpeningLogo.hold(j, k, shift) == 1) k,
      ];
      expect(held(0, 0), [0, 1, 8]);
      expect(held(1, 0), [2, 3, 4]);
      expect(held(2, 0), [5, 6, 7]);
      // Turning, it lets go of one and takes the next.
      expect(OpeningLogo.hold(0, 8, 0.5), closeTo(0.5, 1e-9));
      expect(OpeningLogo.hold(0, 2, 0.5), closeTo(0.5, 1e-9));
      expect(held(0, 1), [0, 1, 2]);
      // A third of a turn on, it looks the same again.
      expect(held(0, 3), held(1, 0));
    });

    test('the dots sit on a ring of nine round three', () {
      for (var k = 0; k < 9; k++) {
        expect(
          (OpeningLogo.outer(k) - openingCentre).distance,
          closeTo(OpeningLogo.ring, 1e-9),
        );
      }
      expect(OpeningLogo.outer(0).dx, closeTo(openingCentre.dx, 1e-9));
      expect(OpeningLogo.outer(0).dy, lessThan(openingCentre.dy));
      for (var j = 0; j < 3; j++) {
        // Three outer steps on, an inner dot is where the next one was.
        final turned = OpeningLogo.innerAt(j, 3);
        expect(
          (turned - OpeningLogo.innerAt((j + 1) % 3)).distance,
          lessThan(1e-9),
        );
      }
    });
  });

  group('the opening, moment by moment', () {
    const dot = 10.0;

    Offset logoSpot(JoshPart part, [double shift = 0]) => part.isInner
        ? OpeningLogo.innerAt(part.dot, shift)
        : OpeningLogo.outer(part.dot);

    for (final cut in OpeningCut.values) {
      test(
        '${cut.name}: starts as one dot in the middle and ends in the app',
        () {
          final start = openingFrame(cut, 0, dot: dot);
          expect(start.blobs, hasLength(12));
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

    test('full: splits into three goo arms, then sketches the logo', () {
      final split = openingFrame(OpeningCut.full, 0.6, dot: dot);
      final spots = {for (final blob in split.blobs) blob.at}
        ..remove(openingCentre);
      expect(spots, hasLength(3));
      // Each arm hangs off the middle by the goo of the logo's clusters.
      expect(
        split.links.take(openingLogoLinks).where((l) => l == 1),
        hasLength(9),
      );

      final sketch = openingFrame(OpeningCut.full, 1.47, dot: dot);
      for (final part in JoshPart.values) {
        final blob = sketch.blobs[part.index];
        expect((blob.at - logoSpot(part)).distance, lessThan(1e-9));
        expect(blob.radius, closeTo(OpeningLogo.dot, 1e-9));
        expect(blob.fill, lessThan(0.2));
        expect(blob.outline, greaterThan(0.5));
      }
      expect(sketch.links, everyElement(0));
      expect(sketch.guides, greaterThan(0.9));
      expect(openingFrame(OpeningCut.full, 1.5, dot: dot).guides, 1);
    });

    test('full: fills the logo in, names it, and turns its middle', () {
      final built = openingFrame(OpeningCut.full, 2.01, dot: dot);
      for (final blob in built.blobs) {
        expect(blob.fill, closeTo(1, 0.01));
        expect(blob.outline, closeTo(0, 0.01));
      }
      final logo = built.links.take(openingLogoLinks).toList();
      expect(logo.where((l) => l > 0.99), hasLength(9));
      expect(logo.where((l) => l > 0.01), hasLength(9));
      expect(built.links.skip(openingLogoLinks), everyElement(0));

      final turning = openingFrame(OpeningCut.full, 2.45, dot: dot);
      expect(
        turning.links.take(openingLogoLinks).where((l) => l > 0 && l < 1),
        isNotEmpty,
      );
      expect(turning.name, greaterThan(0.9));
      expect(openingFrame(OpeningCut.full, 2.4, dot: dot).name, 1);

      final turned = openingFrame(OpeningCut.full, 2.87, dot: dot);
      for (final part in JoshPart.values) {
        expect(
          (turned.blobs[part.index].at - logoSpot(part, 3)).distance,
          lessThan(1e-6),
        );
      }
    });

    test('full: the dots gather into Josh, who cheers, then goes', () {
      final gathered = openingFrame(OpeningCut.full, 3.55, dot: dot);
      for (final part in JoshPart.values) {
        final blob = gathered.blobs[part.index];
        expect((blob.at - part.at).distance, lessThan(1e-9));
        expect(blob.radius, closeTo(part.radius, 1e-9));
      }
      expect(gathered.links.take(openingLogoLinks), everyElement(0));
      expect(gathered.links.skip(openingLogoLinks), everyElement(1));
      expect(gathered.arms, 1);

      final cheering = openingFrame(OpeningCut.full, 4.4, dot: dot);
      expect(cheering.colour, 1);
      expect(cheering.name, 1);
      expect(cheering.joshSeconds, greaterThan(0.5));
      expect(cheering.shrink, 0);

      final gone = openingFrame(OpeningCut.full, 5.45, dot: dot);
      expect(gone.shrink, 1);
      expect(gone.name, 0);
    });

    test('quick: the logo and the name, then Josh, in under 3 seconds', () {
      final logo = openingFrame(OpeningCut.quick, 0.6, dot: dot);
      for (final blob in logo.blobs) {
        expect(blob.radius, closeTo(OpeningLogo.dot, 1e-9));
      }
      expect(logo.name, 1);
      final josh = openingFrame(OpeningCut.quick, 1.5, dot: dot);
      expect(josh.colour, 1);
      for (final part in JoshPart.values) {
        expect((josh.blobs[part.index].at - part.at).distance, lessThan(1e-9));
      }
      expect(josh.name, 1);
      expect(OpeningCut.quick.seconds, lessThan(3));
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

      await _playThrough(tester, OpeningCut.quick);
      await tester.pump();
      expect(_opening(), findsNothing);
      // The same app, never rebuilt from scratch.
      expect(tester.state<_AppState>(find.byType(_App)), same(app));
      await tester.tap(find.byType(_App));
      await tester.pump();
      expect(find.text('the app, 1 taps'), findsOneWidget);
    });

    testWidgets('a slow frame slows it down instead of skipping it', (
      tester,
    ) async {
      await _pump(tester, cut: OpeningCut.full);
      await tester.pump();
      // The app's first screen taking two seconds to build.
      await tester.pump(const Duration(seconds: 2));
      final painter =
          tester.widget<CustomPaint>(_opening()).painter! as OpeningPainter;
      expect(painter.time.value * OpeningCut.full.seconds, lessThan(0.05));
      await _playThrough(tester, OpeningCut.full);
      await tester.pump();
      expect(_opening(), findsNothing);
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
      await _playThrough(tester, OpeningCut.quick);
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('the app')), findsOneWidget);
      semantics.dispose();
    });
  });
}
