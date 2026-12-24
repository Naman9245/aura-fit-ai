import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/step_counter.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

/// A phone that has walked [today] steps today and [yesterday] yesterday,
/// and [lately] of today's since a moment ago.
class _FakeSteps implements StepCounter {
  _FakeSteps({this.today = 0, this.yesterday = 0, this.allowed = false});

  bool allowed;
  int today;
  int yesterday;
  int lately = 0;
  bool started = false;

  @override
  Future<StepStatus> status() async =>
      StepStatus(available: true, allowed: allowed);

  @override
  Future<bool> requestPermission() async => allowed = true;

  @override
  Future<void> start() async => started = true;

  @override
  Future<void> stop() async => started = false;

  @override
  Future<int?> stepsBetween(DateTime from, DateTime to) async {
    if (from.day != testNow.day) return yesterday;
    return from == DateTime(from.year, from.month, from.day) ? today : lately;
  }
}

Future<void> _plan(ProfileRepository repo) => repo.saveProfile(
  ProfileAnswers(
    goal: GoalType.loseFat,
    birthDate: DateTime(1998, 5, 10),
    sex: Sex.female,
    heightCm: 162,
    weightKg: 65,
    activity: ActivityLevel.lightlyActive,
  ),
);

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    300,
    scrollable: find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last,
  );
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('allowing the phone to count brings in today and yesterday', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      final phone = _FakeSteps(today: 4200, yesterday: 9100);
      final db = await pumpAura(
        tester,
        startAt: Routes.train,
        seed: _plan,
        overrides: [stepCounterProvider.overrideWithValue(phone)],
      );

      final button = find.text('Count my steps');
      await _scrollTo(tester, button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(phone.started, isTrue);
      expect(find.text('Count my steps'), findsNothing);
      expect(find.textContaining('4,200 /'), findsOneWidget);
      expect(
        find.text('Counted by your phone. Tap to correct it.'),
        findsOneWidget,
      );
      final yesterday = await tester.runAsync(
        () => LogRepository(db).getDay(DateTime(2026, 11, 21)),
      );
      expect(yesterday!.steps, 9100);
    });
  });

  testWidgets('steps taken off stay off, and the phone’s count comes back '
      'only when asked for', (tester) async {
    var now = testNow;
    await withClock(Clock(() => now), () async {
      final phone = _FakeSteps(today: 4200, allowed: true);
      await pumpAura(
        tester,
        startAt: Routes.train,
        seed: _plan,
        overrides: [stepCounterProvider.overrideWithValue(phone)],
      );
      // Every five minutes the phone looks again.
      Future<void> later() async {
        now = now.add(const Duration(minutes: 5));
        await tester.pump(const Duration(minutes: 5));
        await tester.pumpAndSettle();
      }

      await _scrollTo(tester, find.text('Steps today'));
      expect(find.textContaining('4,200 /'), findsOneWidget);

      await tester.tap(find.text('Steps today'));
      await tester.pumpAndSettle();
      expect(find.text('Use my phone’s count'), findsNothing);
      await tester.tap(find.text('Remove steps'));
      await tester.pumpAndSettle();
      expect(find.text('Removed 4,200 steps'), findsOneWidget);
      expect(
        find.text('You removed today’s steps. Tap to count them again.'),
        findsOneWidget,
      );
      phone.today = 4350;
      for (var i = 0; i < 3; i++) {
        await later();
        expect(find.textContaining(RegExp('^0 /')), findsOneWidget);
      }

      await tester.tap(find.text('Steps today'));
      await tester.pumpAndSettle();
      expect(
        find.text('You removed these, so your phone leaves them alone.'),
        findsOneWidget,
      );
      expect(find.text('Remove steps'), findsNothing);
      await tester.tap(find.text('Use my phone’s count'));
      await tester.pumpAndSettle();
      expect(find.textContaining('4,350 /'), findsOneWidget);
      expect(
        find.text('Counted by your phone. Tap to correct it.'),
        findsOneWidget,
      );

      // A number of your own stays too, and grows with what you walk next.
      await tester.tap(find.text('Steps today'));
      await tester.pumpAndSettle();
      await tester.drag(find.text('steps'), const Offset(0, 2000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save steps'));
      await tester.pumpAndSettle();
      expect(find.textContaining(RegExp('^500 /')), findsOneWidget);
      expect(
        find.text('Set by you, and your phone adds what you walk after.'),
        findsOneWidget,
      );
      phone
        ..today = 4400
        ..lately = 50;
      await later();
      expect(find.textContaining(RegExp('^550 /')), findsOneWidget);
    });
  });
}
