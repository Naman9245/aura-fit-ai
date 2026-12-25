import 'package:aurafit/data/account_data.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/sync/sync_engine.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/day_steps.dart';
import 'package:aurafit/services/streak.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_sync_remote.dart';

final _day = DateTime(2026, 12, 23);

DateTime _at(int hour, [int minute = 0]) =>
    DateTime(_day.year, _day.month, _day.day, hour, minute);

/// One of someone's phones: its own diary and step count, in one account.
class _Phone {
  _Phone(this.remote);

  final FakeSyncRemote remote;
  final db = AppDatabase(NativeDatabase.memory());
  late final log = LogRepository(db);

  /// Walks this phone was carried on: when, and how many steps.
  final walks = <(DateTime, int)>[];

  Future<void> onboard() => withClock(
    Clock.fixed(_at(0, 1)),
    () => ProfileRepository(db).saveProfile(
      ProfileAnswers(
        goal: GoalType.loseFat,
        birthDate: DateTime(1996, 5, 10),
        sex: Sex.female,
        heightCm: 155,
        weightKg: 50,
        activity: ActivityLevel.sedentary,
      ),
    ),
  );

  /// What the app does every few minutes: brings the phone's count in.
  Future<void> count(DateTime now) => withClock(Clock.fixed(now), () async {
    if (!await log.startPhoneSteps()) return;
    final from = await log.phoneStepsFrom(_day);
    if (from == null || !from.isBefore(now)) return;
    final steps = walks
        .where((walk) => !walk.$1.isBefore(from) && walk.$1.isBefore(now))
        .fold(0, (sum, walk) => sum + walk.$2);
    await log.savePhoneSteps(day: _day, from: from, steps: steps);
  });

  Future<void> sync(DateTime now) => withClock(
    Clock.fixed(now),
    () => SyncEngine(
      db,
      remote,
      clock: () => now,
      log: (_) {},
    ).sync('account-1', agreed: true),
  );

  Future<DaySteps> steps() async =>
      DaySteps.of((await log.getDay(_day)).stepsSamples);
}

void main() {
  late FakeSyncRemote remote;
  late _Phone a;
  late _Phone b;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    remote = FakeSyncRemote();
    a = _Phone(remote);
    b = _Phone(remote);
    await a.onboard();
    await a.sync(_at(0, 2));
    await b.sync(_at(0, 3));
    // Both have been in the account since the day began.
    await a.count(_at(0, 4));
    await b.count(_at(0, 4));
  });
  tearDown(() async {
    await a.db.close();
    await b.db.close();
  });

  Future<void> bothShow(int steps) async {
    expect((await a.steps()).total, steps, reason: 'the first phone');
    expect((await b.steps()).total, steps, reason: 'the second phone');
  }

  for (final (name, order) in [
    ('first', (_Phone a, _Phone b) => [a, b, a, b]),
    ('second', (_Phone a, _Phone b) => [b, a, b, a]),
  ]) {
    group('with the $name phone syncing first,', () {
      Future<void> syncAll(DateTime now) async {
        for (final phone in order(a, b)) {
          await phone.sync(now);
        }
      }

      test('a walk with both phones counts once, and the next one after it '
          'too', () async {
        for (final phone in [a, b]) {
          phone.walks.add((_at(8), 4000));
          await phone.count(_at(9));
        }
        await syncAll(_at(9, 5));
        await bothShow(4000);
        // Again, with nothing new.
        for (final phone in [a, b]) {
          await phone.count(_at(9, 10));
        }
        await syncAll(_at(9, 15));
        await bothShow(4000);

        // A later walk with only the second phone.
        b.walks.add((_at(18), 1000));
        for (final phone in [a, b]) {
          await phone.count(_at(19));
        }
        await syncAll(_at(19, 5));
        await bothShow(5000);
      });

      test('phones that counted differently show the higher count', () async {
        a.walks.add((_at(8), 4000));
        b.walks.addAll([(_at(8), 3900), (_at(17), 2500)]);
        for (final phone in [a, b]) {
          await phone.count(_at(18));
        }
        await syncAll(_at(18, 5));
        await bothShow(6400);
      });

      test('what was typed in on one phone is the last word on the '
          'other', () async {
        for (final phone in [a, b]) {
          phone.walks.add((_at(8), 4000));
          await phone.count(_at(9));
        }
        await syncAll(_at(9, 5));
        await withClock(
          Clock.fixed(_at(10)),
          () => a.log.setStepsForDay(day: _day, steps: 2500),
        );
        // The second phone hasn't heard, and goes on counting.
        b.walks.add((_at(10, 30), 300));
        a.walks.add((_at(10, 30), 280));
        await b.count(_at(11));
        await a.count(_at(11));
        await syncAll(_at(11, 5));
        expect((await a.steps()).total, 2780);
        expect((await a.steps()).by, StepsBy.hand);
        // Now it has.
        await b.count(_at(11, 10));
        await syncAll(_at(11, 15));
        await bothShow(2800);
      });

      test('steps taken off on one phone stay off on the other', () async {
        for (final phone in [a, b]) {
          phone.walks.add((_at(8), 4000));
          await phone.count(_at(9));
        }
        await syncAll(_at(9, 5));
        await withClock(
          Clock.fixed(_at(10)),
          () => a.log.removeSteps(day: _day),
        );
        b.walks.add((_at(10, 30), 300));
        await b.count(_at(11));
        await syncAll(_at(11, 5));
        await b.count(_at(12));
        await syncAll(_at(12, 5));
        await bothShow(0);
        expect((await b.steps()).by, StepsBy.removed);
        for (final phone in [a, b]) {
          final diary = await phone.log.watchStreakDiary().first;
          expect(diary.on(_day), isNot(contains(StreakNeed.steps)));
        }
      });

      test('two numbers typed in are not added up: the later one '
          'stays', () async {
        await withClock(
          Clock.fixed(_at(10)),
          () => a.log.setStepsForDay(day: _day, steps: 2500),
        );
        await withClock(
          Clock.fixed(_at(11)),
          () => b.log.setStepsForDay(day: _day, steps: 6000),
        );
        await syncAll(_at(11, 5));
        await bothShow(6000);
      });
    });
  }

  test('a new phone goes on from what the old one counted', () async {
    a.walks.add((_at(8), 6000));
    await a.count(_at(14));
    await a.sync(_at(14, 1));

    final fresh = _Phone(remote);
    addTearDown(fresh.db.close);
    await fresh.sync(_at(15));
    await fresh.count(_at(15, 1));
    expect((await fresh.steps()).total, 6000);
    fresh.walks.add((_at(18), 2000));
    await fresh.count(_at(19));
    await fresh.count(_at(19, 5));
    expect((await fresh.steps()).total, 8000);
    await fresh.sync(_at(19, 6));
    await a.sync(_at(19, 7));
    expect((await a.steps()).total, 8000);
  });

  test('signing out and in on one phone keeps the count and adds to '
      'it', () async {
    a.walks.add((_at(8), 3000));
    await a.count(_at(9));
    await a.sync(_at(9, 5));
    await AccountData(a.db).removeAll();
    await a.sync(_at(10));
    await a.count(_at(10, 1));
    a.walks.add((_at(12), 700));
    await a.count(_at(13));
    await a.count(_at(13, 5));
    expect((await a.steps()).total, 3700);
  });

  group('days from before counts kept when they began', () {
    HealthSampleRow row(
      double value, {
      required DateTime created,
      required DateTime measured,
      SampleSource source = SampleSource.phone,
      DateTime? started,
    }) => HealthSampleRow(
      id: '$value',
      metric: HealthMetric.steps,
      day: _day,
      value: value,
      startedAt: started,
      measuredAt: measured,
      source: source,
      createdAt: created,
      updatedAt: measured,
      dirty: false,
    );

    int total(List<HealthSampleRow> rows) {
      final there = DaySteps.of(rows).total;
      expect(DaySteps.of(rows.reversed).total, there, reason: 'in any order');
      return there;
    }

    test('one phone’s day stays as it was', () {
      expect(total([row(5200, created: _at(8), measured: _at(21))]), 5200);
      // A number typed in, and what the phone counted after it.
      expect(
        total([
          row(
            2000,
            created: _at(8),
            measured: _at(10),
            source: SampleSource.manual,
          ),
          row(700, created: _at(10, 5), measured: _at(21)),
        ]),
        2700,
      );
      // Signed out at 9 and back in at 10.
      expect(
        total([
          row(3000, created: _at(8), measured: _at(9)),
          row(700, created: _at(10), measured: _at(21)),
        ]),
        3700,
      );
    });

    test('two phones that both counted all day count once', () {
      expect(
        total([
          row(4000, created: _at(8), measured: _at(20)),
          row(4000, created: _at(9), measured: _at(21)),
        ]),
        4000,
      );
    });

    test('the first count after the update goes over the old one', () {
      expect(
        total([
          row(3000, created: _at(8), measured: _at(12)),
          row(3100, created: _at(13), measured: _at(13), started: _day),
        ]),
        3100,
      );
    });

    test('counts that partly ran together are never added up', () {
      final counts = [
        row(3000, created: _at(8), measured: _at(12), started: _day),
        row(2500, created: _at(11), measured: _at(16), started: _at(10)),
        row(900, created: _at(17), measured: _at(21), started: _at(16)),
      ];
      // The first or the second, and then the third.
      expect(total(counts), 3900);
    });
  });
}
