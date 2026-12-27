import 'dart:convert';
import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/data_export.dart';
import 'package:aurafit/services/data_restore.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 11, 29, 20);
DateTime _daysAgo(int n) => DateTime(_now.year, _now.month, _now.day - n);
const _nine = Duration(hours: 9);

ProfileAnswers _profile({double weightKg = 80}) => ProfileAnswers(
  goal: GoalType.loseFat,
  birthDate: DateTime(1998, 1, 1),
  sex: Sex.male,
  heightCm: 175,
  weightKg: weightKg,
  activity: ActivityLevel.lightlyActive,
  diet: DietType.nonVeg,
);

/// The old phone: a profile, a training plan, meals, weigh-ins, water,
/// steps, a saved meal and a workout, over a few days.
Future<String> _oldPhoneBackup() async {
  final db = AppDatabase(NativeDatabase.memory());
  try {
    final profiles = ProfileRepository(db);
    final logs = LogRepository(db);
    await withClock(Clock.fixed(_daysAgo(10)), () async {
      await profiles.saveProfile(_profile());
      await profiles.saveTraining(
        place: TrainingPlace.gym,
        days: 4,
        experience: Experience.intermediate,
      );
    });
    for (var d = 5; d >= 1; d--) {
      await withClock(
        Clock.fixed(_daysAgo(d).add(const Duration(hours: 9))),
        () async {
          await logs.logEntry(
            NewMealEntry(
              name: 'Poha',
              meal: Meal.breakfast,
              day: _daysAgo(d),
              portionUnit: 'katori',
              portionCount: 1,
              grams: 150,
              kcal: 240,
              proteinG: 5,
              carbsG: 42,
              fatG: 6,
              source: EntrySource.search,
            ),
          );
          await logs.saveWeightForDay(day: _daysAgo(d), weightKg: 80 - d / 10);
          await logs.addWater(day: _daysAgo(d));
          await logs.setStepsForDay(day: _daysAgo(d), steps: 8000 + d);
          // One day the phone counted on after them.
          if (d == 3) {
            await logs.savePhoneSteps(
              day: _daysAgo(d),
              from: (await logs.phoneStepsFrom(_daysAgo(d)))!,
              steps: 500,
            );
          }
        },
      );
    }
    await logs.saveMealTemplate(
      name: 'My thali',
      items: const [
        SavedMealDraftItem(
          name: 'Phulka',
          portionUnit: 'medium roti',
          portionCount: 2,
          grams: 80,
          kcal: 194,
          proteinG: 7,
          carbsG: 40,
          fatG: 1,
        ),
      ],
    );
    await withClock(
      Clock.fixed(_daysAgo(2).add(const Duration(hours: 19))),
      () async {
        await WorkoutRepository(db).saveSession(
          day: _daysAgo(2),
          workoutKey: 'upper_a',
          title: 'UPPER BODY A',
          sets: const [
            LoggedSet(exercise: 'bench_press', reps: 8, kg: 40, done: true),
          ],
          startedAt: _daysAgo(2).add(const Duration(hours: 18)),
        );
      },
    );
    final files = await DataExporter(db).buildExport();
    return files.firstWhere((f) => f.name.endsWith('.json')).content;
  } finally {
    await db.close();
  }
}

void main() {
  late String backup;

  setUpAll(() async {
    backup = await withClock(Clock.fixed(_now), _oldPhoneBackup);
  });

  test('a new phone with its own start gets the old one back, once', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final profiles = ProfileRepository(db);
    final logs = LogRepository(db);
    // The new phone: set up again today, with a weigh-in and steps for a
    // day the backup also has.
    await withClock(Clock.fixed(_now), () async {
      await profiles.saveProfile(_profile(weightKg: 79));
      await logs.saveWeightForDay(day: _daysAgo(1), weightKg: 79.5);
      await logs.setStepsForDay(day: _daysAgo(1), steps: 3000);
    });

    final report = await withClock(
      Clock.fixed(_now),
      () => DataRestorer(db).restore(backup),
    );
    expect(report.meals, 5);
    // Six weigh-ins in the backup (one from setting up), but yesterday's
    // stays the new phone's.
    expect(report.weighIns, 5);
    expect(report.workouts, 1);
    expect(report.savedMeals, 1);
    expect(report.profile, isFalse);
    expect(report.summary, startsWith('Added 5 meals, 5 weigh-ins, 1 workout'));

    final weighIns = await (db.select(
      db.weightLogs,
    )..where((w) => w.deletedAt.isNull())).get();
    // Today's from setting up, yesterday's, and five from the backup.
    expect(weighIns, hasLength(7));
    expect(weighIns.firstWhere((w) => w.day == _daysAgo(1)).weightKg, 79.5);
    // Steps for yesterday aren't doubled; the other days come back.
    final steps =
        await (db.select(db.healthSamples)..where(
              (s) =>
                  s.metric.equalsValue(HealthMetric.steps) &
                  s.deletedAt.isNull(),
            ))
            .get();
    expect(steps.where((s) => s.day == _daysAgo(1)).single.value, 3000);
    // Both of a day's readings do: what was typed in, and the phone's.
    expect(steps, hasLength(6));
    expect(
      steps
          .where((s) => s.day == _daysAgo(3))
          .fold<double>(0, (sum, s) => sum + s.value),
      8503,
    );
    // One active goal: the backup's came back as history.
    final goals = await db.select(db.goals).get();
    expect(goals.where((g) => g.endedAt == null), hasLength(1));
    expect(goals, hasLength(2));
    // The profile is the new one, with the old plan's training filled in.
    final profile = await db.select(db.profiles).getSingle();
    expect(profile.trainingPlace, TrainingPlace.gym);
    expect(profile.trainingDays, 4);
    // Everything restored waits to go to the account.
    final meals = await db.select(db.mealEntries).get();
    expect(meals.every((m) => m.dirty), isTrue);
    final items = await db.select(db.savedMealItems).get();
    expect(items.single.name, 'Phulka');

    // The same file again adds nothing.
    final again = await withClock(
      Clock.fixed(_now),
      () => DataRestorer(db).restore(backup),
    );
    expect(again.added, 0);
    expect(again.summary, startsWith('Nothing new to add'));
    expect(await db.select(db.mealEntries).get(), hasLength(5));
  });

  test('an empty phone gets the profile and plan too', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final report = await withClock(
      Clock.fixed(_now),
      () => DataRestorer(db).restore(backup),
    );
    expect(report.profile, isTrue);
    expect(report.weighIns, 6);
    final profile = await db.select(db.profiles).getSingle();
    expect(profile.heightCm, 175);
    final active = await (db.select(
      db.goals,
    )..where((g) => g.endedAt.isNull())).get();
    expect(active, hasLength(1));
  });

  group('weekend flex', () {
    late String flexed;

    /// The calories of the last ten days, and of the eight to come.
    Future<List<int>> days(AppDatabase db) async {
      final goals = await db.select(db.goals).get();
      final history = TargetHistory(goals, today: _daysAgo(0));
      return [
        for (var d = 10; d > -9; d--) history.on(_daysAgo(d))!.caloriesKcal,
      ];
    }

    late List<int> before;
    setUpAll(() async {
      final db = AppDatabase(NativeDatabase.memory());
      final profiles = ProfileRepository(db);
      Future<void> at(int daysAgo, Future<void> Function() action) =>
          withClock(Clock.fixed(_daysAgo(daysAgo).add(_nine)), action);
      await at(10, () => profiles.saveProfile(_profile()));
      await at(6, () => profiles.setWeekendFlex(on: true));
      before = await days(db);
      flexed = (await DataExporter(db).buildExport()).first.content;
      await db.close();
    });

    test('comes back with the plan, and every day’s target', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await withClock(
        Clock.fixed(_now),
        () => DataRestorer(db).restore(flexed),
      );
      final active = await ProfileRepository(db).activeGoal();
      expect(active!.weekdayCutKcal, 100);
      expect(await days(db), before);
      // Today is a Sunday, the 29th.
      expect(before[10], active.caloriesKcal + 500);
    });

    test('a phone with its own plan keeps it, and gets the old days', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final profiles = ProfileRepository(db);
      await withClock(Clock.fixed(_now), () async {
        await profiles.saveProfile(_profile());
        await DataRestorer(db).restore(flexed);
      });
      expect((await profiles.activeGoal())!.weekdayCutKcal, isNull);
      final after = await days(db);
      expect(after.take(10), before.take(10));
      expect(after.skip(10).toSet(), hasLength(1), reason: 'it’s off here');
    });

    test('an export from before there was any leaves it off', () async {
      final json = jsonDecode(flexed) as Map<String, Object?>;
      for (final goal in json['goals']! as List<Object?>) {
        (goal! as Map<String, Object?>).remove('weekday_cut_kcal');
      }
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final report = await withClock(
        Clock.fixed(_now),
        () => DataRestorer(db).restore(jsonEncode(json)),
      );
      expect(report.count(RestoreOutcome.alreadyHere), 0);
      expect(
        (await ProfileRepository(db).activeGoal())!.weekdayCutKcal,
        isNull,
      );
    });
  });

  test('one with more rows than any diary is refused, and nothing '
      'changes', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    String file(int rows) => jsonEncode({
      'app': 'AURA FIT AI',
      'exported_at': '2026-11-20T10:00:00.000Z',
      'weight_logs': [
        {
          'id': '019a0000-0000-7000-8000-000000000001',
          'day': '2026-11-15',
          'weight_kg': 70,
        },
      ],
      'health_samples': List.filled(rows - 1, 0),
    });
    await expectLater(
      DataRestorer(db).restore(file(DataRestorer.maxRows + 1)),
      throwsA(isA<BackupTooBigException>()),
    );
    expect(await db.select(db.weightLogs).get(), isEmpty);
    final report = await DataRestorer(db).restore(file(DataRestorer.maxRows));
    expect(report.weighIns, 1);
  });

  test('the picked file is read as text, whatever is in it', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final phone =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const files = MethodChannel('com.naman9245.aurafit/files');
    addTearDown(() => phone.setMockMethodCallHandler(files, null));
    Uint8List? picked;
    phone.setMockMethodCallHandler(files, (call) async {
      expect(call.method, 'pickFile');
      return picked;
    });
    const picking = PhoneFilePicking();
    expect(await picking.pickText(), isNull);
    picked = utf8.encode('{"name": "Priya’s dāl"}');
    expect(await picking.pickText(), '{"name": "Priya’s dāl"}');
    // A photo, say: not a backup, and not a crash either.
    picked = Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 0x00]);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await expectLater(
      DataRestorer(db).restore((await picking.pickText())!),
      throwsA(isA<NotABackupException>()),
    );
  });

  test('anything else is refused, and nothing changes', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final restorer = DataRestorer(db);
    for (final text in [
      'kcal,protein\n1,2',
      '{"app": "Some other app"}',
      '[1, 2, 3]',
      '',
    ]) {
      await expectLater(
        restorer.restore(text),
        throwsA(isA<NotABackupException>()),
        reason: text,
      );
    }
    // A row the phone can't take is skipped, not the whole file.
    final json = jsonDecode(backup) as Map<String, Object?>;
    final meals = (json['meal_entries']! as List<Object?>).toList();
    meals.add({...meals.first! as Map<String, Object?>, 'id': 'x', 'kcal': -5});
    json['meal_entries'] = meals;
    final report = await withClock(
      Clock.fixed(_now),
      () => restorer.restore(jsonEncode(json)),
    );
    expect(report.meals, 5);
    expect(report.count(RestoreOutcome.damaged, RestoreKind.meal), 1);
    expect(report.count(RestoreOutcome.alreadyHere), 0);
  });

  test(
    'a damaged workout stays out, and the good ones come back once',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final json = jsonDecode(backup) as Map<String, Object?>;
      final good =
          (json['workouts']! as List<Object?>).single! as Map<String, Object?>;
      final set =
          (good['sets']! as List<Object?>).single! as Map<String, Object?>;
      Map<String, Object?> damaged(String id, Object? sets) => {
        ...good,
        'id': id,
        // Later than the good one, so it would be the one to start from.
        'started_at': '2026-11-28T10:00:00.000Z',
        'sets': sets,
      };
      json['workouts'] = [
        damaged('no exercise', [
          {'reps': 8, 'kg': 40, 'done': true},
        ]),
        damaged('wrong types', [
          {...set, 'reps': 'eight'},
        ]),
        damaged('out of range', [
          {...set, 'kg': -40},
        ]),
        damaged('one bad set of two', [set, 5]),
        damaged('not a list', 'bench press'),
        damaged('too many', List.filled(201, set)),
        {...good, 'id': 7},
        {...good, 'id': 'no title', 'title': null},
        good,
      ];
      Future<RestoreReport> restore() => withClock(
        Clock.fixed(_now),
        () => DataRestorer(db).restore(jsonEncode(json)),
      );

      final report = await restore();
      int damagedOnes(RestoreReport report) =>
          report.count(RestoreOutcome.damaged, RestoreKind.workout);
      expect((report.workouts, damagedOnes(report)), (1, 8));
      expect(
        report.count(RestoreOutcome.alreadyHere),
        0,
        reason: 'none of them was here',
      );
      expect(
        report.summary,
        endsWith('8 workouts in the file are damaged, so they were left out.'),
      );
      expect((await db.select(db.workoutSessions).getSingle()).id, good['id']);
      final last = await WorkoutRepository(db).lastTime('bench_press');
      expect(last.sets.single.reps, 8);

      // The same file again adds nothing.
      final again = await restore();
      expect((again.added, damagedOnes(again)), (0, 8));
      expect(await db.select(db.workoutSessions).get(), hasLength(1));
    },
  );

  group('each thing in the file is reported for what became of it', () {
    const base = {
      'app': 'AURA FIT AI',
      'exported_at': '2026-11-29T10:00:00.000Z',
    };
    Map<String, Object?> weighIn(String id, String day, [Object? kg = 70]) => {
      'id': id,
      'day': day,
      'weight_kg': kg,
    };
    Map<String, Object?> water(String id, {String metric = 'water_ml'}) => {
      'id': id,
      'day': '2026-11-20',
      'metric': metric,
      'value': 250,
      'source': 'manual',
      'measured_at': '2026-11-20T10:00:00.000Z',
    };

    test('here, removed here, clashing, newer and damaged', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final restorer = DataRestorer(db);
      await restorer.restore(
        jsonEncode({
          ...base,
          'weight_logs': [
            weighIn('here', '2026-11-20'),
            weighIn('removed', '2026-11-21'),
          ],
        }),
      );
      await (db.update(db.weightLogs)..where((w) => w.id.equals('removed')))
          .write(WeightLogsCompanion(deletedAt: Value(_now)));

      final report = await restorer.restore(
        jsonEncode({
          ...base,
          'weight_logs': [
            weighIn('here', '2026-11-20'),
            weighIn('removed', '2026-11-21'),
            weighIn('same day', '2026-11-20'),
            weighIn('new', '2026-11-22'),
            weighIn('heavy', '2026-11-23', 5000),
            weighIn('no such day', 'Tuesday'),
            weighIn('no weight', '2026-11-24', null),
            {'day': '2026-11-25', 'weight_kg': 70},
            7,
          ],
          'health_samples': [water('w1'), water('w2', metric: 'heartbeats')],
          'goals': 'none',
        }),
      );

      int of(RestoreOutcome outcome, RestoreKind kind) =>
          report.count(outcome, kind);
      expect(of(RestoreOutcome.added, RestoreKind.weighIn), 1);
      expect(of(RestoreOutcome.alreadyHere, RestoreKind.weighIn), 1);
      expect(of(RestoreOutcome.removedHere, RestoreKind.weighIn), 1);
      expect(of(RestoreOutcome.clash, RestoreKind.weighIn), 1);
      expect(of(RestoreOutcome.damaged, RestoreKind.weighIn), 5);
      expect(of(RestoreOutcome.added, RestoreKind.other), 1);
      expect(of(RestoreOutcome.newer, RestoreKind.other), 1);
      expect(of(RestoreOutcome.damaged, RestoreKind.other), 1);
      expect(report.title, 'Partly restored');
      expect(
        report.summary,
        'Added 1 weigh-in and 1 other entry. '
        '1 entry was already on this phone. '
        '1 entry you removed on this phone stays removed. '
        '1 entry was left out because this phone has its own for that day or '
        'goal. '
        '1 other entry came from a newer version of the app and was left out. '
        'Update the app, then restore again. '
        '5 weigh-ins and 1 other entry in the file are damaged, so they were '
        'left out.',
      );
      expect(
        (await db.select(db.weightLogs).get()).map((w) => w.id),
        unorderedEquals(['here', 'removed', 'new']),
      );
    });

    test('a saved meal with one bad food stays out whole', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final json = jsonDecode(backup) as Map<String, Object?>;
      final meal =
          (json['saved_meals']! as List<Object?>).single!
              as Map<String, Object?>;
      final item =
          (meal['items']! as List<Object?>).single! as Map<String, Object?>;
      final report = await DataRestorer(db).restore(
        jsonEncode({
          ...base,
          'saved_meals': [
            {
              ...meal,
              'items': [
                item,
                {...item, 'id': 'other', 'kcal': -1},
              ],
            },
          ],
        }),
      );
      expect(report.count(RestoreOutcome.damaged, RestoreKind.savedMeal), 1);
      expect(report.title, 'Nothing added');
      expect(await db.select(db.savedMeals).get(), isEmpty);
      expect(await db.select(db.savedMealItems).get(), isEmpty);
    });

    // The app's own database runs beside the screens and wraps its errors, so
    // both ways of opening one.
    for (final (how, open) in [
      ('in memory', (File _) => NativeDatabase.memory()),
      ('as the app opens it', NativeDatabase.createInBackground),
    ]) {
      test('a phone with no space left adds nothing at all, $how', () async {
        final folder = await Directory.systemTemp.createTemp('aura-restore');
        final db = AppDatabase(open(File('${folder.path}/diary.sqlite')));
        addTearDown(() async {
          await db.close();
          await folder.delete(recursive: true);
        });
        final restorer = DataRestorer(db);
        await restorer.restore(
          jsonEncode({
            ...base,
            'weight_logs': [weighIn('mine', '2026-11-01')],
          }),
        );
        final file = jsonEncode({
          ...base,
          'weight_logs': [
            weighIn('mine', '2026-11-01'),
            weighIn('bad', '2026-11-02', 5000),
            for (var i = 0; i < 2000; i++)
              weighIn(
                'n$i',
                DateTime.utc(2010, 1, i + 1).toIso8601String().substring(0, 10),
              ),
          ],
        });
        final pages = await db.customSelect('PRAGMA page_count').getSingle();
        final full = pages.data.values.single! as int;
        await db.customSelect('PRAGMA max_page_count = ${full + 4}').get();

        await expectLater(restorer.restore(file), throwsA(isA<Exception>()));
        expect((await db.select(db.weightLogs).get()).map((w) => w.id), [
          'mine',
        ]);

        // With space again, the same file goes in, and the row that breaks a
        // rule is only that row.
        await db.customSelect('PRAGMA max_page_count = 100000').get();
        final report = await restorer.restore(file);
        expect(report.weighIns, 2000);
        expect(report.count(RestoreOutcome.damaged), 1);
        expect(report.count(RestoreOutcome.alreadyHere), 1);
      });
    }
  });
}
