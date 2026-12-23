import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stage.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/features/opening/opening.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  Opening opening = const Opening(OpeningCut.quick),
  bool still = false,
}) async {
  if (still) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final container = ProviderContainer();
  addTearDown(container.dispose);
  final shutter = opening.shutter();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        builder: (context, app) => ShutterHost(first: shutter, child: app!),
        home: const _App(),
      ),
    ),
  );
  return container;
}

/// How far down the app is: 0 once it's in its place.
double _down(WidgetTester tester) => tester.getTopLeft(find.byType(_App)).dy;

bool _playing() => StageHand.isAway;

/// Plays it as a phone would, at 60 frames a second, and says how long it
/// took to be over.
Future<double> _playThrough(WidgetTester tester) async {
  var seconds = 0.0;
  while (_playing()) {
    if (seconds > 8) fail('It never ends');
    await tester.pump(const Duration(microseconds: 16667));
    seconds += 1 / 60;
  }
  await tester.pump();
  return seconds;
}

void main() {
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

    test(
      'it remembers the day, and Jeet pulls once he has taken over',
      () async {
        SharedPreferences.setMockInitialValues({});
        await withClock(Clock.fixed(DateTime(2026, 12, 1, 8)), () async {
          final first = await openingForToday();
          expect(first.cut, OpeningCut.full);
          expect(first.who, Who.josh);
          expect((await openingForToday()).cut, OpeningCut.quick);
        });
        SharedPreferences.setMockInitialValues({'handover_seen': true});
        await withClock(Clock.fixed(DateTime(2026, 12, 2, 8)), () async {
          expect((await openingForToday()).who, Who.jeet);
        });
      },
    );
  });

  group('playing over the app', () {
    for (final cut in OpeningCut.values) {
      for (final who in Who.values) {
        testWidgets('${who.name}, ${cut.name}: brings it down, then leaves '
            'it as it was', (tester) async {
          await _pump(tester, opening: Opening(cut, who));
          final app = tester.state<_AppState>(find.byType(_App));
          expect(_playing(), isTrue);
          expect(_down(tester), lessThan(-600), reason: 'above the screen');
          // A tap there would skip it, never reach the app.
          expect(app.taps, 0);

          final seconds = await _playThrough(tester);
          expect(seconds, cut == OpeningCut.full ? lessThan(4) : lessThan(2.8));
          expect(_down(tester), 0);
          // The same app, never built again.
          expect(tester.state<_AppState>(find.byType(_App)), same(app));
          await tester.tap(find.byType(_App));
          await tester.pump();
          expect(find.text('the app, 1 taps'), findsOneWidget);
        });
      }
    }

    testWidgets('the dot is where the launch screen left it, from the first '
        'frame', (tester) async {
      const opening = Opening(OpeningCut.quick);
      await _pump(tester, opening: opening);
      // Before anything has moved: one round blue dot in the very middle.
      final screen = tester.getSize(find.byType(ShutterHost));
      expect(
        find.descendant(
          of: find.byType(StageView),
          matching: find.byType(CustomPaint),
        ),
        paints
          ..translate(x: screen.width / 2, y: screen.height / 2)
          ..scale()
          ..circle(radius: openingDotRadius, color: AuraColors.volt),
      );
      await _playThrough(tester);
    });

    testWidgets('the app only ever comes down, once he has hold of it', (
      tester,
    ) async {
      await _pump(tester);
      var lowest = -10000.0;
      while (_playing()) {
        await tester.pump(const Duration(microseconds: 16667));
        final now = _down(tester);
        // It may give a little, like a blind, but never springs back up.
        expect(now, greaterThan(lowest - 60));
        if (now > lowest) lowest = now;
        expect(now, lessThan(12), reason: 'never past its place');
      }
      await tester.pump();
      expect(_down(tester), 0);
    });

    testWidgets('a slow frame slows it down instead of skipping it', (
      tester,
    ) async {
      await _pump(tester, opening: const Opening(OpeningCut.full));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      // The app's first screen taking two seconds to build.
      await tester.pump(const Duration(seconds: 2));
      expect(_down(tester), lessThan(-600));
      expect(await _playThrough(tester), greaterThan(2));
    });

    testWidgets('a tap skips it without reaching the app', (tester) async {
      await _pump(tester, opening: const Opening(OpeningCut.full));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(_playing(), isFalse);
      expect(_down(tester), 0);
      expect(find.text('the app, 0 taps'), findsOneWidget);
    });

    testWidgets('the home-screen widget skips it', (tester) async {
      final container = await _pump(
        tester,
        opening: const Opening(OpeningCut.full),
      );
      await tester.pump(const Duration(milliseconds: 300));
      container.read(openingSkipProvider.notifier).now();
      await tester.pumpAndSettle();
      expect(_playing(), isFalse);
      expect(_down(tester), 0);
    });

    testWidgets('doesn\'t play when the phone removes animations', (
      tester,
    ) async {
      await _pump(tester, still: true);
      expect(_playing(), isFalse);
      expect(_down(tester), 0);
      expect(find.text('the app, 0 taps'), findsOneWidget);
    });

    testWidgets('tells a screen reader what\'s happening', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);
      expect(find.bySemanticsLabel('AURA FIT AI is opening'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('the app')), findsNothing);
      await _playThrough(tester);
      expect(find.bySemanticsLabel(RegExp('the app')), findsOneWidget);
      semantics.dispose();
    });
  });
}
