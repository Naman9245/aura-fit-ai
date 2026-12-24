import 'package:aurafit/buddies/gaze.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stages.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Josh at the top of a page that goes on far below the screen, as the Food
/// page does after a few meals.
Widget _page(ScrollController scroll) => Scaffold(
  body: ListView(
    controller: scroll,
    children: [
      const SizedBox(
        height: 240,
        child: BuddyHost(who: Who.josh, stage: StandStage.new),
      ),
      Builder(
        builder: (context) => TextButton(
          onPressed: () => StageHand.feed(context),
          child: const Text('Log it'),
        ),
      ),
      const SizedBox(height: 3000),
    ],
  ),
);

/// Opens the page, logs something, and gives back where the bite goes: he
/// watches it all the way.
Future<List<Offset>> _logIt(
  WidgetTester tester,
  ScrollController scroll, {
  GlobalKey<NavigatorState>? navigator,
}) async {
  addTearDown(scroll.dispose);
  await tester.pumpWidget(
    MaterialApp(navigatorKey: navigator, home: _page(scroll)),
  );
  // He comes in a moment after the page does.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(find.text('Log it'));
  await tester.pump();
  final bite = <Offset>[];
  void watch() => bite.add(Gaze.now.at);
  Gaze.now.addListener(watch);
  addTearDown(() => Gaze.now.removeListener(watch));
  await tester.pump(const Duration(milliseconds: 100));
  expect(bite, isNotEmpty, reason: 'nothing flies to him');
  return bite;
}

/// One frame, with nothing broken in it. What can't be built turns into a
/// grey box, and the bite's own would cover the whole screen.
Future<void> _frame(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 16));
  expect(tester.takeException(), isNull);
  expect(find.byType(ErrorWidget), findsNothing);
}

void main() {
  testWidgets('a bite goes the way he went when a swipe takes him away', (
    tester,
  ) async {
    final scroll = ScrollController();
    final bite = await _logIt(tester, scroll);
    final josh = tester.state(find.byType(BuddyHost));

    while (josh.mounted) {
      scroll.jumpTo(scroll.offset + 70);
      await _frame(tester);
    }
    final gone = bite.length;
    for (var i = 0; i < 40; i++) {
      await _frame(tester);
    }

    final after = bite.sublist(gone - 1);
    expect(after.length, greaterThan(5), reason: 'it had landed already');
    for (var i = 1; i < after.length; i++) {
      expect(after[i].dy, lessThan(after[i - 1].dy), reason: 'it came back');
    }
    expect(after.last.dy, lessThan(0), reason: 'off the top, like him');
  });

  testWidgets('a bite lands all the same when his page closes', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final bite = await _logIt(tester, ScrollController(), navigator: navigator);
    final josh = tester.state(find.byType(BuddyHost));

    navigator.currentState!
        .pushAndRemoveUntil(
          PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            pageBuilder: (_, _, _) => const Text('The next page'),
          ),
          (_) => false,
        )
        .ignore();
    await _frame(tester);
    await _frame(tester);
    expect(josh.mounted, isFalse);
    final gone = bite.length;
    for (var i = 0; i < 40; i++) {
      await _frame(tester);
    }

    expect(bite.length, greaterThan(gone + 5), reason: 'it had landed already');
    expect(find.text('The next page'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
