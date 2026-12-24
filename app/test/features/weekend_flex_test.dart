import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/home_widget.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

/// Thursday 24 December 2026, after lunch.
final _thursday = DateTime(2026, 12, 24, 13);

/// A plan from 1 December: 1,461 kcal, with 100 to spare above 1,200.
Future<void> _plan(
  ProfileRepository repo, {
  double heightCm = 160,
  double weightKg = 63.9,
  ActivityLevel activity = ActivityLevel.lightlyActive,
  bool flex = false,
}) => withClock(Clock.fixed(DateTime(2026, 12, 1, 9)), () async {
  await repo.saveProfile(
    ProfileAnswers(
      goal: GoalType.loseFat,
      birthDate: DateTime(1996, 5, 10),
      sex: Sex.female,
      heightCm: heightCm,
      weightKg: weightKg,
      activity: activity,
    ),
  );
  if (flex) await repo.setWeekendFlex(on: true);
});

/// The home-screen widget, for what it was sent last.
class _Widget implements HomeScreenWidget {
  WidgetNumbers? last;

  @override
  Stream<void> get actionWaiting => const Stream.empty();

  @override
  Future<void> show(WidgetNumbers? numbers) async => last = numbers;

  @override
  Future<WidgetAction?> takeAction() async => null;
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
}

/// The card, which starts below the edge of the screen.
Future<void> _toTheSwitch(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('Weekend flex'),
    200,
    scrollable: find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last,
  );
  await tester.pumpAndSettle();
}

Future<void> _flip(WidgetTester tester) async {
  await _toTheSwitch(tester);
  await _tap(tester, find.byType(Switch));
}

bool _isOn(WidgetTester tester) =>
    tester.widget<Switch>(find.byType(Switch)).value;

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(AuraTabBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

Future<List<GoalRow>> _goals(WidgetTester tester, AppDatabase db) async =>
    (await tester.runAsync(() => db.select(db.goals).get()))!;

void main() {
  testWidgets('turned on, every page has the day’s own number', (tester) async {
    await withClock(Clock.fixed(_thursday), () async {
      final widget = _Widget();
      final db = await pumpAura(
        tester,
        startAt: Routes.today,
        seed: _plan,
        // Something on both days, for their pages on Progress.
        seedDb: (db) async {
          final log = LogRepository(db);
          await log.addWater(day: DateTime(2026, 12, 23));
          await log.addWater(day: DateTime(2026, 12, 24));
        },
        overrides: [homeScreenWidgetProvider.overrideWithValue(widget)],
      );
      expect(find.text('1,461 goal'), findsOneWidget);
      expect(widget.last!.kcalTargets, List.filled(14, 1461));

      await _tap(tester, find.text('Targets'));
      expect(
        find.bySemanticsLabel(RegExp('1,461 kilocalories a day')),
        findsOneWidget,
      );
      expect(find.text('kcal\na day'), findsOneWidget);
      expect(find.text('159'), findsOneWidget, reason: 'carbs');

      await _flip(tester);
      expect(_isOn(tester), isTrue);
      expect(
        find.text(
          '100 kcal less a day from Monday to Friday, 500 more on Sunday. '
          'The week adds up to the same.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'This Sunday gets 200, for Thursday and Friday. Then it’s 500. '
          'Protein and fat stay the same, only carbs change.',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'This week: Monday to Wednesday 1,461, Thursday to Friday 1,361, '
          'Saturday 1,461, Sunday 1,661 kilocalories',
        ),
        findsOneWidget,
      );
      await tester.drag(find.text('Weekend flex'), const Offset(0, 800));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp('1,361 kilocalories today')),
        findsOneWidget,
      );
      expect(find.text('kcal\ntoday'), findsOneWidget);
      expect(find.text('Above the safe minimum'), findsOneWidget);
      for (final (name, grams) in [
        ('Protein', '115'),
        ('Carbs', '134'),
        ('Fat', '41'),
      ]) {
        expect(find.text(grams), findsOneWidget, reason: name);
      }

      await _tap(tester, find.text('How we calculated this'));
      final working = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      Future<void> reads(Finder what) async {
        await tester.scrollUntilVisible(what, 200, scrollable: working.last);
        expect(what, findsOneWidget);
      }

      await reads(find.text('4. The safe minimum'));
      // What the goal comes to, and that it's above the minimum.
      expect(find.text('1,461 kcal'), findsNWidgets(2));
      await reads(find.text('5. Weekend flex'));
      await reads(find.textContaining('Today gives 100 kcal.'));
      await reads(find.text('1,361 kcal today'));
      await reads(find.text('A quarter of 1,461 kcal, at 9 kcal a gram'));
      await reads(find.text('134 g'));
      await reads(
        find.textContaining('worked out on your phone on 1 December 2026'),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      await _tap(tester, find.text('Change my details'));
      expect(find.text('Your target today'), findsOneWidget);
      expect(find.text('1,361'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('1,361 goal'), findsOneWidget);
      await _tap(tester, find.text('Yesterday'));
      expect(find.text('1,461 goal'), findsOneWidget);

      await _openTab(tester, 'Progress');
      for (final (day, target) in [('24', '1,361'), ('23', '1,461')]) {
        await _tap(
          tester,
          find.bySemanticsLabel(RegExp('^$day December(, today)?: ')),
        );
        expect(find.text('0 of $target kcal'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      expect(widget.last!.kcalTargets, [
        1361, 1361, 1461, 1661, //
        1361, 1361, 1361, 1361, 1361, 1461, 1961, //
        1361, 1361, 1361, //
      ]);
      expect(widget.last!.toMap()['kcalTargets'], widget.last!.kcalTargets);
      final goals = await _goals(tester, db);
      expect(goals, hasLength(2));
      expect(goals.where((g) => g.endedAt == null).single.weekdayCutKcal, 100);
    });
  });

  testWidgets('the app open over the weekend goes on to each day’s number', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 25, 23, 58);
    await withClock(Clock(() => now), () async {
      final widget = _Widget();
      await pumpAura(
        tester,
        startAt: Routes.today,
        seed: (repo) => _plan(repo, flex: true),
        overrides: [homeScreenWidgetProvider.overrideWithValue(widget)],
      );
      expect(find.text('Friday, 25 December'), findsOneWidget);
      expect(find.text('1,361 goal'), findsOneWidget);
      for (final (day, goal, kcal) in [
        ('Saturday, 26 December', '1,461 goal', 1461),
        ('Sunday, 27 December', '1,961 goal', 1961),
        ('Monday, 28 December', '1,361 goal', 1361),
      ]) {
        now = now.add(const Duration(days: 1));
        await tester.pump(const Duration(days: 1));
        await tester.pumpAndSettle();
        expect(find.text(day), findsOneWidget);
        expect(find.text(goal), findsOneWidget);
        expect(widget.last!.kcalTarget, kcal);
      }
      // Yesterday was Sunday.
      await _tap(tester, find.text('Yesterday'));
      expect(find.text('1,961 goal'), findsOneWidget);
    });
  });

  testWidgets('without room it stays off, and says why', (tester) async {
    await withClock(Clock.fixed(_thursday), () async {
      final db = await pumpAura(
        tester,
        startAt: Routes.targets,
        seed: (repo) => _plan(
          repo,
          heightCm: 155,
          weightKg: 50,
          activity: ActivityLevel.sedentary,
        ),
      );
      await _toTheSwitch(tester);
      expect(
        find.text(
          'You’re already at the safe minimum, so there’s nothing to take off '
          'for Sunday.',
        ),
        findsOneWidget,
      );
      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
      await _tap(tester, find.text('Weekend flex'));
      expect(_isOn(tester), isFalse);
      expect((await _goals(tester, db)).single.weekdayCutKcal, isNull);
    });
  });

  testWidgets('with a little room, it takes only that', (tester) async {
    await withClock(Clock.fixed(DateTime(2026, 12, 21, 9)), () async {
      await pumpAura(
        tester,
        startAt: Routes.targets,
        seed: (repo) =>
            _plan(repo, weightKg: 62.7, activity: ActivityLevel.sedentary),
      );
      await _toTheSwitch(tester);
      expect(find.textContaining('63 kcal less a day'), findsOneWidget);
      expect(find.textContaining('315 more on Sunday'), findsOneWidget);
      await _flip(tester);
      // A Monday: this week is a whole one.
      expect(
        find.text('Protein and fat stay the same, only carbs change.'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'This week: Monday to Friday 1,200, Saturday 1,263, '
          'Sunday 1,578 kilocalories',
        ),
        findsOneWidget,
      );
      await tester.drag(find.text('Weekend flex'), const Offset(0, 800));
      await tester.pumpAndSettle();
      expect(find.text('At the safe minimum'), findsOneWidget);
    });
  });

  testWidgets('at the weekend it starts on Monday, and shows that week', (
    tester,
  ) async {
    for (final day in [26, 27]) {
      await withClock(Clock.fixed(DateTime(2026, 12, day, 11)), () async {
        await pumpAura(tester, startAt: Routes.targets, seed: _plan);
        await _flip(tester);
        expect(find.textContaining('It starts on Monday.'), findsOneWidget);
        expect(
          find.bySemanticsLabel(
            'Next week: Monday to Friday 1,361, Saturday 1,461, '
            'Sunday 1,961 kilocalories',
          ),
          findsOneWidget,
        );
        await tester.drag(find.text('Weekend flex'), const Offset(0, 800));
        await tester.pumpAndSettle();
        expect(
          find.bySemanticsLabel(RegExp('1,461 kilocalories today')),
          findsOneWidget,
        );
        await _tap(tester, find.text('How we calculated this'));
        await tester.scrollUntilVisible(
          find.text('5. Weekend flex'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(
          find.text(
            day == 26
                ? 'Saturday stays as it is.'
                : 'It starts on Monday, so today stays as it is.',
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  testWidgets('losing the room leaves it on, and it can be turned off', (
    tester,
  ) async {
    await withClock(Clock.fixed(_thursday), () async {
      final db = await pumpAura(
        tester,
        startAt: Routes.targets,
        // Lighter since Wednesday, and at the safe minimum.
        seed: (repo) async {
          await _plan(repo, activity: ActivityLevel.sedentary, weightKg: 70);
          await withClock(
            Clock.fixed(DateTime(2026, 12, 21, 9)),
            () => repo.setWeekendFlex(on: true),
          );
          await withClock(
            Clock.fixed(DateTime(2026, 12, 23, 9)),
            () => repo.saveProfile(
              ProfileAnswers(
                goal: GoalType.loseFat,
                birthDate: DateTime(1996, 5, 10),
                sex: Sex.female,
                heightCm: 160,
                weightKg: 50,
                activity: ActivityLevel.sedentary,
              ),
            ),
          );
        },
      );
      await _toTheSwitch(tester);
      expect(_isOn(tester), isTrue);
      expect(
        find.textContaining('already at the safe minimum'),
        findsOneWidget,
      );
      // What Monday and Tuesday gave up is still Sunday's.
      expect(
        find.text(
          'This Sunday gets 200, for Monday and Tuesday. Protein and fat stay '
          'the same, only carbs change.',
        ),
        findsOneWidget,
      );
      await _flip(tester);
      expect(_isOn(tester), isFalse);
      expect(find.textContaining('This Sunday'), findsNothing);
      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
      final goals = await _goals(tester, db);
      expect(
        goals.where((g) => g.endedAt == null).single.weekdayCutKcal,
        isNull,
      );
    });
  });

  testWidgets('it opens and closes with less motion too', (tester) async {
    await withClock(Clock.fixed(_thursday), () async {
      await pumpAura(tester, startAt: Routes.targets, seed: _plan, still: true);
      for (final on in [true, false, true]) {
        await _flip(tester);
        expect(_isOn(tester), on);
        expect(
          find.textContaining('This Sunday gets 200'),
          on ? findsOneWidget : findsNothing,
        );
      }
    });
  });
}
