import 'dart:async';

import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/streak.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

/// A diary that can be slow to read, or fail, whenever a test says.
class _Diary extends LogRepository {
  _Diary(super.db);

  /// Nothing comes until this is done.
  Completer<void>? held;
  var broken = false;
  final _breaks = StreamController<void>.broadcast();

  /// Reading fails from now on, and what's on the screen hears of it.
  void breakDown() {
    broken = true;
    _breaks.add(null);
  }

  Stream<T> _read<T>(Stream<T> real) async* {
    await held?.future;
    if (broken) throw Exception('disk');
    final out = StreamController<T>();
    final from = real.listen(out.add, onError: out.addError);
    final breaks = _breaks.stream.listen(
      (_) => out.addError(Exception('disk')),
    );
    try {
      yield* out.stream;
    } finally {
      await from.cancel();
      await breaks.cancel();
    }
  }

  @override
  Stream<DaySummary> watchDay(DateTime day) => _read(super.watchDay(day));

  @override
  Stream<StreakDiary> watchStreakDiary() => _read(super.watchStreakDiary());

  @override
  Stream<List<WeightLogRow>> watchWeighIns({required DateTime from}) =>
      _read(super.watchWeighIns(from: from));

  @override
  Stream<SevenDayAverage> watchSevenDayAverage(DateTime endDay) =>
      _read(super.watchSevenDayAverage(endDay));
}

void main() {
  late _Diary diary;

  Future<void> open(
    WidgetTester tester, {
    String at = Routes.today,
    bool ate = false,
    bool held = false,
    bool broken = false,
  }) async {
    await pumpAura(
      tester,
      startAt: at,
      still: true,
      settle: false,
      seedDb: (db) async {
        await ProfileRepository(db).saveProfile(
          ProfileAnswers(
            goal: GoalType.loseFat,
            birthDate: DateTime(1996, 5, 10),
            sex: Sex.female,
            heightCm: 155,
            weightKg: 50,
            activity: ActivityLevel.sedentary,
            diet: DietType.veg,
          ),
        );
        if (ate) {
          await LogRepository(db).logEntry(
            NewMealEntry(
              name: 'Poha',
              meal: Meal.breakfast,
              day: testNow,
              grams: 150,
              kcal: 240,
              proteinG: 5,
              carbsG: 42,
              fatG: 6,
              source: EntrySource.search,
            ),
          );
        }
      },
      overrides: [
        logRepositoryProvider.overrideWith((ref) {
          diary = _Diary(ref.watch(appDatabaseProvider))
            ..held = held ? Completer<void>() : null
            ..broken = broken;
          return diary;
        }),
      ],
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> wait(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Nothing on the page may pass for a number, or advise on one.
  void expectNoNumbers() {
    expect(find.textContaining(' eaten'), findsNothing);
    expect(find.text('Today’s goals'), findsNothing);
    expect(find.text('Next meal'), findsNothing);
    expect(find.textContaining('Breakfast?'), findsNothing);
    expect(find.text('Log a meal to start it'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('0-day streak')), findsNothing);
  }

  Future<void> at(Future<void> Function() body) =>
      withClock(Clock.fixed(testNow), body);

  testWidgets('Today still being read shows no zero, and an empty day does', (
    tester,
  ) async {
    await at(() async {
      await open(tester, held: true);
      expectNoNumbers();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('couldn’t be read'), findsNothing);

      diary.held!.complete();
      await wait(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('0 eaten'), findsOneWidget);
      expect(find.text('Today’s goals'), findsOneWidget);
    });
  });

  testWidgets('Today that can’t be read says so, and tries again', (
    tester,
  ) async {
    await at(() async {
      await open(tester, ate: true, broken: true);
      expectNoNumbers();
      expect(find.text('Your diary couldn’t be read'), findsOneWidget);

      diary.broken = false;
      await tester.tap(find.text('Try again'));
      await wait(tester);
      expect(find.text('Your diary couldn’t be read'), findsNothing);
      expect(find.text('240 eaten'), findsOneWidget);
    });
  });

  testWidgets('what was read before stays, with its time and no advice', (
    tester,
  ) async {
    await at(() async {
      await open(tester, ate: true);
      expect(find.text('240 eaten'), findsOneWidget);
      expect(find.textContaining('As of'), findsNothing);

      diary.breakDown();
      await wait(tester);
      expect(find.text('240 eaten'), findsOneWidget);
      expect(
        find.text('As of 9:00 am. Anything newer couldn’t be read.'),
        findsOneWidget,
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, -1500));
      await wait(tester);
      expect(find.text('Next meal'), findsNothing);
      await tester.drag(find.byType(ListView).first, const Offset(0, 3000));
      await wait(tester);

      diary.broken = false;
      await tester.tap(find.text('Try again'));
      await wait(tester);
      expect(find.textContaining('As of'), findsNothing);
      expect(find.text('240 eaten'), findsOneWidget);
    });
  });

  testWidgets('Food and Progress don’t call it empty either', (tester) async {
    await at(() async {
      await open(tester, at: Routes.food, ate: true, broken: true);
      await tester.scrollUntilVisible(
        find.text('Your diary couldn’t be read'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
      expect(find.text('Nothing yet'), findsNothing);

      await tester.tap(find.text('Progress'));
      await wait(tester);
      expect(find.text('Your diary couldn’t be read'), findsWidgets);
      expect(find.textContaining('Weigh in every day'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
