import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/features/progress/road.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/streak_days.dart';

Future<void> _plan(ProfileRepository repo) => repo.saveProfile(
  ProfileAnswers(
    goal: GoalType.loseFat,
    birthDate: DateTime(1996, 5, 10),
    sex: Sex.female,
    heightCm: 160,
    weightKg: 63.9,
    activity: ActivityLevel.lightlyActive,
  ),
);

final _today = DateTime(testNow.year, testNow.month, testNow.day);

/// A streak of [days] up to yesterday, and today with only its weight to go.
Future<void> Function(AppDatabase) _nearly(int days) => (db) async {
  final log = LogRepository(db);
  await log.deleteWeightLog((await log.getDay(_today)).weightLog!);
  await logStreak(
    db,
    last: DateTime(_today.year, _today.month, _today.day - 1),
    days: days,
  );
  await log.addWater(day: _today);
  await log.setStepsForDay(day: _today, steps: 5000);
};

const _frame = Duration(microseconds: 16667);

/// He's drawn, but tiny: these are about how he moves.
const _sharp = 0.2;

Future<void> _play(WidgetTester tester, double seconds) async {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    await tester.pump(_frame);
  }
}

RoadStage _stage(WidgetTester tester) =>
    (tester.state(find.byType(RoadCard)) as StageGuest).stage as RoadStage;

double _placeOf(RoadStage stage, int day) => stage.road!.alongFor(day);

/// His feet are under him: a leg never reaches across the road.
void _expectOwnLegs(RoadStage stage, String when) {
  final him = stage.buddy;
  for (final foot in him.feet) {
    expect(
      (foot.p.x - him.x).abs(),
      lessThan(0.6),
      reason: '$when: a foot at ${foot.p}, and he’s at ${him.x}',
    );
    expect((foot.p.y - him.y).abs(), lessThan(0.7), reason: '$when, upright');
  }
}

/// With him drawn, as on a phone: he's what these are about.
void _test(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async {
      BuddyArt.unavailable = false;
      addTearDown(() => BuddyArt.unavailable = true);
      await tester.runAsync(BuddyArt.loadAll);
      await withClock(Clock.fixed(testNow), () async {
        await body(tester);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      });
    });

void main() {
  for (final (who, days, tall) in [
    (Who.josh, 9, 900.0),
    (Who.josh, 40, 640.0),
    (Who.jeet, 80, 900.0),
  ]) {
    _test('${who.name} drops in on day $days once, on his own two legs', (
      tester,
    ) async {
      await pumpAura(
        tester,
        startAt: Routes.today,
        seed: _plan,
        seedDb: (db) => logStreak(db, last: _today, days: days),
        prefs: {'handover_seen': who == Who.jeet},
        settle: false,
        sharp: _sharp,
      );
      tester.view.physicalSize = Size(411, tall) * _sharp;
      await _play(tester, 1);
      await tester.tap(find.bySemanticsLabel('Progress'));

      State? card;
      var landed = 0;
      var inTheAir = false;
      for (var frame = 0; frame < 150; frame++) {
        await tester.pump(_frame);
        if (find.byType(RoadCard).evaluate().isEmpty) continue;
        // The card that comes in is the one that stays: a new one would
        // bring him in all over again.
        card ??= tester.state(find.byType(RoadCard));
        expect(tester.state(find.byType(RoadCard)), same(card));
        final stage = _stage(tester);
        expect(stage.who, who);
        _expectOwnLegs(stage, 'frame $frame');
        if (inTheAir && !stage.buddy.air) landed++;
        inTheAir = stage.buddy.air;
      }
      expect(landed, 1);
      final stage = _stage(tester);
      expect(stage.along, _placeOf(stage, days));
      expect(stage.buddy.y, closeTo(stage.buddy.floor, 0.02));
    });
  }

  _test('walked along the road and let go, he runs back to today', (
    tester,
  ) async {
    await pumpAura(
      tester,
      startAt: Routes.progress,
      seed: _plan,
      seedDb: (db) => logStreak(db, last: _today, days: 9),
      settle: false,
      sharp: _sharp,
    );
    await _play(tester, 2.5);
    final stage = _stage(tester);
    final home = _placeOf(stage, 9);
    final him = find.bySemanticsLabel(RegExp('^Josh, on day 9'));

    final finger = await tester.startGesture(tester.getCenter(him));
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(-6, 0));
      await tester.pump(_frame);
      _expectOwnLegs(stage, 'walking');
    }
    expect(stage.along, lessThan(home - 80));
    await finger.up();
    await _play(tester, 1.2);
    expect(stage.along, home);
    expect(stage.running, isFalse);
    expect(find.text('Back to today!'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^9-day streak')), findsOneWidget);

    // Caught on his way back and let go at once, he still gets there.
    final again = await tester.startGesture(tester.getCenter(him));
    for (var i = 0; i < 20; i++) {
      await again.moveBy(const Offset(-6, 0));
      await tester.pump(_frame);
    }
    await again.up();
    await tester.pump(_frame);
    await tester.pump(_frame);
    final caught = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel(RegExp('^Josh, on day'))),
    );
    await _play(tester, 0.4);
    await caught.up();
    await _play(tester, 1.5);
    expect(stage.along, home);
    expect(stage.running, isFalse);
  });

  _test('the last of the three logged from the road: the day counts, and he '
      'jumps for it', (tester) async {
    await pumpAura(
      tester,
      startAt: Routes.progress,
      seed: _plan,
      seedDb: _nearly(9),
      settle: false,
      sharp: _sharp,
    );
    await _play(tester, 2.5);
    expect(find.bySemanticsLabel(RegExp('^9-day streak')), findsOneWidget);
    expect(find.bySemanticsLabel('Water, logged'), findsOneWidget);
    expect(find.bySemanticsLabel('Steps, logged'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Weight, not logged'));
    await _play(tester, 1);
    await tester.tap(find.text('Save weight'));
    // Back from the sheet, he drops in on the new day, and jumps.
    final stage = _stage(tester);
    var jumps = 0;
    var inTheAir = false;
    for (var i = 0; i < 120; i++) {
      await tester.pump(_frame);
      _expectOwnLegs(stage, 'coming back');
      if (inTheAir && !stage.buddy.air) jumps++;
      inTheAir = stage.buddy.air;
    }
    expect(jumps, 2);
    expect(stage.along, _placeOf(stage, 10));
    expect(find.bySemanticsLabel(RegExp('^10-day streak')), findsOneWidget);
    expect(find.bySemanticsLabel('Weight, logged'), findsOneWidget);

    // Undo: it's 9 again.
    await tester.tap(find.text('Undo'));
    await _play(tester, 0.5);
    expect(find.bySemanticsLabel(RegExp('^9-day streak')), findsOneWidget);
    expect(stage.along, _placeOf(stage, 9));
  });

  _test('a day that counts while he’s there: he runs on to it', (tester) async {
    final db = await pumpAura(
      tester,
      startAt: Routes.progress,
      seed: _plan,
      seedDb: _nearly(3),
      settle: false,
      sharp: _sharp,
    );
    await _play(tester, 2.5);
    final stage = _stage(tester);
    final from = stage.along;
    LogRepository(db).saveWeightForDay(day: _today, weightKg: 64).ignore();
    final places = <double>{};
    for (var i = 0; i < 60; i++) {
      await tester.pump(_frame);
      places.add(stage.along);
      _expectOwnLegs(stage, 'running on');
      // The new number is up from the start: it doesn't go back.
      if (stage.along > from) {
        expect(find.bySemanticsLabel(RegExp('^4-day streak')), findsOneWidget);
      }
    }
    expect(places.length, greaterThan(6), reason: 'he runs, not jumps');
    expect(stage.along, _placeOf(stage, 4));
    expect(stage.running, isFalse);
  });
}
