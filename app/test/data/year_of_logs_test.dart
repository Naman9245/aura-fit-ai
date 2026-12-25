import 'dart:convert';
import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/data_export.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// A year of heavy use: 14 dishes a day, a weigh-in, four glasses of water
/// and steps every day, and a workout most days. Today, Food and Progress
/// must stay quick for someone who's logged that much.
void main() {
  final today = DateTime(2026, 11, 29);
  late AppDatabase db;

  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('aurafit_year');
    // A real file, as on the phone, in write-ahead mode.
    db = AppDatabase(NativeDatabase(File('${dir.path}/aurafit.sqlite')));
    final now = DateTime.now();
    await db.batch((batch) {
      var n = 0;
      String id() => 'year-${n++}';
      for (var d = 0; d < 365; d++) {
        final day = DateTime(today.year, today.month, today.day - d);
        for (var i = 0; i < 14; i++) {
          batch.insert(
            db.mealEntries,
            MealEntriesCompanion.insert(
              id: id(),
              foodId: Value(
                '019a9000-0000-7000-8000-${(121 + i % 40).toRadixString(16).padLeft(12, '0')}',
              ),
              name: 'Dish ${i % 40}',
              meal: Meal.values[i % 4],
              day: day,
              portionUnit: const Value('katori'),
              portionCount: const Value(1),
              grams: 150,
              kcal: 180,
              proteinG: 6,
              carbsG: 25,
              fatG: 5,
              eatenAt: day.add(Duration(hours: 7 + i)),
              source: EntrySource.search,
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
        batch.insert(
          db.weightLogs,
          WeightLogsCompanion.insert(
            id: id(),
            day: day,
            weightKg: 80 - d / 100,
            createdAt: now,
            updatedAt: now,
          ),
        );
        for (var w = 0; w < 4; w++) {
          batch.insert(
            db.healthSamples,
            HealthSamplesCompanion.insert(
              id: id(),
              metric: HealthMetric.waterMl,
              day: day,
              value: 250,
              measuredAt: day.add(Duration(hours: 9 + w)),
              source: SampleSource.manual,
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
        batch.insert(
          db.healthSamples,
          HealthSamplesCompanion.insert(
            id: id(),
            metric: HealthMetric.steps,
            day: day,
            value: 8000,
            measuredAt: day.add(const Duration(hours: 22)),
            source: SampleSource.phone,
            createdAt: now,
            updatedAt: now,
          ),
        );
        if (day.weekday != DateTime.sunday && d.isEven) {
          batch.insert(
            db.workoutSessions,
            WorkoutSessionsCompanion.insert(
              id: id(),
              day: day,
              workoutKey: 'push',
              title: 'PUSH DAY',
              sets: const Value(
                '[{"exercise":"bench_press","reps":8,"kg":40,"done":true}]',
              ),
              setsDone: 12,
              setsPlanned: 15,
              startedAt: day.add(const Duration(hours: 18)),
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
      }
    });
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
  });

  test('a year of logs: Today, Food and Progress stay quick', () async {
    final meals = await db.select(db.mealEntries).get();
    expect(meals.length, greaterThanOrEqualTo(5000));

    final logs = LogRepository(db);
    final workouts = WorkoutRepository(db);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final queries = <String, Future<Object?> Function()>{
      'today': () => logs.getDay(today),
      '7-day average': () => logs.watchSevenDayAverage(today).first,
      'days logged': () => logs.watchLoggedDays().first,
      'streak': () async {
        final diary = await logs.watchStreakDiary().first;
        expect(diary.upTo(today), 365);
        expect(diary.best(today), 365);
        return diary;
      },
      'weight trend': () => logs
          .watchWeighIns(from: today.subtract(const Duration(days: 84)))
          .first,
      'recent dishes': () => logs.watchRecentFoods().first,
      'last portions': () => logs.watchLastPortions().first,
      'usual lunch': () => logs.watchUsualFoods(Meal.lunch).first,
      'this week’s workouts': () => workouts
          .watchBetween(monday, monday.add(const Duration(days: 6)))
          .first,
      'workout days': () => workouts.watchWorkoutDays().first,
      'last sets': () => workouts.lastTime('bench_press'),
    };

    await withClock(
      Clock.fixed(today.add(const Duration(hours: 13))),
      () async {
        for (final MapEntry(key: name, value: query) in queries.entries) {
          await query(); // Warm up, as the app does when a tab opens.
          final times = <int>[];
          for (var run = 0; run < 5; run++) {
            final watch = Stopwatch()..start();
            await query();
            times.add(watch.elapsedMicroseconds);
          }
          times.sort();
          final median = times[times.length ~/ 2] / 1000;
          // ignore: avoid_print
          print('$name: ${median.toStringAsFixed(1)} ms');
          // A desktop runs these several times faster than a budget phone;
          // this leaves room for that and for slow test machines.
          expect(median, lessThan(60), reason: name);
        }
      },
    );
  });

  test('a backup of it fits in what the phone reads, seven times', () async {
    final files = await DataExporter(db).buildExport();
    final json = files.firstWhere((file) => file.name.endsWith('.json'));
    final size = utf8.encode(json.content).length;
    // ignore: avoid_print
    print('a year’s backup: ${(size / 1024 / 1024).toStringAsFixed(1)} MB');
    // MAX_BACKUP_BYTES in MainActivity.kt.
    expect(size * 7, lessThan(25 * 1024 * 1024));
  });
}
