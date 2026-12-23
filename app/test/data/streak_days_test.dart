import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/streak.dart';
import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/streak_days.dart';

void main() {
  final day = DateTime(2026, 12, 23);
  late AppDatabase db;
  late LogRepository log;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    log = LogRepository(db);
  });
  tearDown(() => db.close());

  Future<StreakDiary> diary() => log.watchStreakDiary().first;

  test('water, steps and weight each tick their day, and food none', () async {
    await log.logEntry(
      NewMealEntry(
        name: 'Toast',
        meal: Meal.breakfast,
        day: day,
        grams: 60,
        kcal: 150,
        proteinG: 6,
        carbsG: 28,
        fatG: 2,
        source: EntrySource.search,
      ),
    );
    expect((await diary()).on(day), isEmpty);
    await log.addWater(day: day);
    expect((await diary()).on(day), {StreakNeed.water});
    await log.setStepsForDay(day: day, steps: 4000);
    expect((await diary()).missing(day), [StreakNeed.weight]);
    final weighed = await log.saveWeightForDay(day: day, weightKg: 70);
    expect((await diary()).upTo(day), 1);

    // Taking one of them back takes the day back.
    await weighed.undo();
    expect((await diary()).missing(day), [StreakNeed.weight]);
    await log.saveWeightForDay(day: day, weightKg: 70);
    final removed = await log.removeSteps(day: day);
    expect((await diary()).missing(day), [StreakNeed.steps]);
    expect((await diary()).upTo(day), 0);
    await removed.undo();
    expect((await diary()).upTo(day), 1);
  });

  test(
    'the phone’s own steps count, but don’t make a day look logged',
    () async {
      await log.savePhoneSteps(day: day, from: day, steps: 900);
      var now = await diary();
      expect(now.on(day), {StreakNeed.steps});
      expect(now.byHand(day), isFalse);
      expect(now.start, isNull);
      await log.setStepsForDay(day: day, steps: 1000);
      now = await diary();
      expect(now.byHand(day), isTrue);
      expect(now.start, day);
    },
  );

  test('it changes as soon as something is logged', () async {
    await logStreak(db, last: day.subtract(const Duration(days: 1)), days: 5);
    final seen = <int>[];
    final watching = log.watchStreakDiary().listen(
      (diary) => seen.add(diary.upTo(day)),
    );
    addTearDown(watching.cancel);
    await pumpEventQueue();
    await log.addWater(day: day);
    await log.setStepsForDay(day: day, steps: 4000);
    await log.saveWeightForDay(day: day, weightKg: 70);
    await pumpEventQueue();
    expect(seen.first, 5);
    expect(seen.last, 6);
  });

  group('steps', () {
    /// What the phone does every few minutes: [counted] steps between two
    /// times, asked for from where the diary says.
    Future<void> sync(int Function(DateTime from) counted) async {
      final from = await log.phoneStepsFrom(day);
      if (from == null) return;
      await log.savePhoneSteps(day: day, from: from, steps: counted(from));
    }

    Future<int> steps() async => (await log.getDay(day)).steps;
    Future<StepsBy> by() async => (await log.getDay(day)).stepsBy;

    test('the phone’s count only goes up', () async {
      expect(await by(), StepsBy.nobody);
      await sync((_) => 3000);
      expect(await steps(), 3000);
      expect(await by(), StepsBy.phone);
      await sync((_) => 2500);
      expect(await steps(), 3000);
      await sync((_) => 3100);
      expect(await steps(), 3100);
      expect((await log.getDay(day)).stepsSamples, hasLength(1));
      expect(await log.savePhoneSteps(day: day, from: day, steps: 0), isFalse);
    });

    test(
      'removed steps stay removed, until the count is wanted back',
      () async {
        await sync((_) => 3000);
        final removed = await log.removeSteps(day: day);
        expect(removed.message, 'Removed 3,000 steps');
        expect(await steps(), 0);
        expect(await by(), StepsBy.removed);
        for (var i = 1; i < 4; i++) {
          await sync((_) => 3000 + i * 40);
          expect(await steps(), 0, reason: 'sync $i');
        }

        final back = await log.usePhoneSteps(day: day);
        await sync((_) => 3200);
        expect(await steps(), 3200);
        expect(await by(), StepsBy.phone);

        // Undo goes back to how it was: off, and staying off.
        await back.undo();
        expect(await steps(), 0);
        expect(await by(), StepsBy.removed);
        await sync((_) => 3300);
        expect(await steps(), 0);
        // And undoing the removal brings the phone's count back too.
        await removed.undo();
        expect(await steps(), 3000);
        await sync((_) => 3300);
        expect(await steps(), 3300);
      },
    );

    test(
      'a number typed in is kept, and the phone adds what comes after',
      () async {
        final at = DateTime(2026, 12, 23, 10);
        await withClock(Clock.fixed(at), () async {
          await sync((_) => 5000);
          // The phone counted too many.
          await log.setStepsForDay(day: day, steps: 2000);
        });
        expect(await by(), StepsBy.hand);
        expect(await log.phoneStepsFrom(day), at);
        await sync((from) => from == at ? 0 : 5100);
        expect(await steps(), 2000);
        await withClock(
          Clock.fixed(at.add(const Duration(hours: 1))),
          () => sync((from) => from == at ? 700 : 5800),
        );
        expect(await steps(), 2700);
        expect(await by(), StepsBy.hand);
        // The phone's own part never goes down either.
        await sync((_) => 650);
        expect(await steps(), 2700);

        // Typing again starts from the new number, with nothing on top.
        final again = await withClock(
          Clock.fixed(at.add(const Duration(hours: 2))),
          () => log.setStepsForDay(day: day, steps: 4000),
        );
        expect(again.message, 'Updated steps to 4,000');
        expect(await steps(), 4000);
        await again.undo();
        expect(await steps(), 2700);
        expect(await log.phoneStepsFrom(day), at);
      },
    );

    test('a count asked for before they were removed is thrown away', () async {
      await sync((_) => 3000);
      // The phone is still counting as they're removed.
      final from = (await log.phoneStepsFrom(day))!;
      final removed = await log.removeSteps(day: day);
      expect(
        await log.savePhoneSteps(day: day, from: from, steps: 3100),
        isFalse,
      );
      expect(await steps(), 0);

      // Undo after a count came in for a typed number: only what was there
      // before comes back.
      await removed.undo();
      final at = DateTime(2026, 12, 23, 10);
      final typed = await withClock(
        Clock.fixed(at),
        () => log.setStepsForDay(day: day, steps: 100),
      );
      await sync((_) => 60);
      expect(await steps(), 160);
      await typed.undo();
      expect(await steps(), 3000);
      expect(await by(), StepsBy.phone);
    });
  });
}
