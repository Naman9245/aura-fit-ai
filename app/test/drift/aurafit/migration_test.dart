// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v6.dart' as v6;
import 'generated/schema_v7.dart' as v7;
import 'generated/schema_v8.dart' as v8;
import 'generated/schema_v9.dart' as v9;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // Every schema update, with no data: the migrated tables must come out
    // exactly as a fresh install makes them.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  // A phone from the Foundation build has a profile, a weigh-in and a goal,
  // none of them sent anywhere yet. Sync's tables arrive empty, and those
  // rows stay exactly as they were, still marked to send.
  test('v1 to v2 keeps what onboarding saved, still to send', () async {
    // 22 Nov 2026, 09:30 IST, in seconds since the epoch.
    const saved = 1795320000;
    const goalId = '019a8c3e-6a00-7000-8000-000000000001';
    const weightId = '019a8c3e-6a00-7000-8000-000000000002';

    final profile = v1.ProfilesData(
      dirty: 1,
      id: 1,
      birthDate: '1996-05-10',
      sex: 'female',
      heightCm: 155,
      activityLevel: 'sedentary',
      dietType: 'veg',
      trainingPlace: null,
      experience: null,
      createdAt: saved,
      updatedAt: saved,
      deletedAt: null,
    );
    final goal = v1.GoalsData(
      dirty: 1,
      id: goalId,
      goalType: 'lose_fat',
      targetWeightKg: null,
      basisWeightKg: 50,
      caloriesKcal: 1200,
      proteinG: 90,
      carbsG: 120,
      fatG: 40,
      waterMl: 1750,
      steps: 8000,
      formulaVersion: 'v1',
      startedAt: saved,
      endedAt: null,
      createdAt: saved,
      updatedAt: saved,
      deletedAt: null,
    );
    final weight = v1.WeightLogsData(
      dirty: 1,
      id: weightId,
      day: '2026-11-22',
      weightKg: 50,
      createdAt: saved,
      updatedAt: saved,
      deletedAt: null,
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(oldDb.profiles, profile);
        batch.insert(oldDb.goals, goal);
        batch.insert(oldDb.weightLogs, weight);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.profiles).get(), [
          v2.ProfilesData.fromJson(profile.toJson()),
        ]);
        expect(await newDb.select(newDb.goals).get(), [
          v2.GoalsData.fromJson(goal.toJson()),
        ]);
        expect(await newDb.select(newDb.weightLogs).get(), [
          v2.WeightLogsData.fromJson(weight.toJson()),
        ]);
        expect(await newDb.select(newDb.syncCursors).get(), isEmpty);
        expect(await newDb.select(newDb.syncAccount).get(), isEmpty);
      },
    );
  });

  // v3 rebuilds the tables with the server's limits. A signed-in phone's
  // rows, all inside those limits, come through the rebuild unchanged.
  test('v2 to v3 keeps every row through the rebuild', () async {
    const saved = 1795320000;
    final profile = v2.ProfilesData(
      dirty: 0,
      id: 1,
      birthDate: '1996-05-10',
      sex: 'female',
      heightCm: 155,
      activityLevel: 'sedentary',
      dietType: null,
      trainingPlace: 'gym',
      experience: 'beginner',
      createdAt: saved,
      updatedAt: saved,
      deletedAt: null,
    );
    final goal = v2.GoalsData(
      dirty: 1,
      id: '019a8c3e-6a00-7000-8000-000000000001',
      goalType: 'lose_fat',
      targetWeightKg: 48,
      basisWeightKg: 50,
      caloriesKcal: 1200,
      proteinG: 90,
      carbsG: 135,
      fatG: 33,
      waterMl: 1750,
      steps: 8000,
      formulaVersion: 'v1',
      startedAt: saved,
      endedAt: null,
      createdAt: saved,
      updatedAt: saved,
      deletedAt: null,
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(oldDb.profiles, profile);
        batch.insert(oldDb.goals, goal);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.profiles).get(), [
          v3.ProfilesData.fromJson(profile.toJson()),
        ]);
        expect(await newDb.select(newDb.goals).get(), [
          v3.GoalsData.fromJson(goal.toJson()),
        ]);
      },
    );
  });

  test('v3 to v4 backfills diary day on meals and health samples', () async {
    final when = DateTime(2026, 11, 22, 13, 15);
    final stamp = when.millisecondsSinceEpoch ~/ 1000;
    final meal = v3.MealEntriesData(
      dirty: 1,
      id: '019a8c3e-6a00-7000-8000-000000000010',
      foodId: null,
      name: 'Dal tadka',
      meal: 'lunch',
      grams: 150,
      kcal: 180,
      proteinG: 9,
      carbsG: 24,
      fatG: 5,
      eatenAt: stamp,
      source: 'manual',
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: null,
    );
    final sample = v3.HealthSamplesData(
      dirty: 1,
      id: '019a8c3e-6a00-7000-8000-000000000011',
      metric: 'water_ml',
      value: 250,
      measuredAt: stamp,
      source: 'manual',
      createdAt: stamp,
      updatedAt: stamp,
      deletedAt: null,
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 3,
      newVersion: 4,
      createOld: v3.DatabaseAtV3.new,
      createNew: v4.DatabaseAtV4.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(oldDb.mealEntries, meal);
        batch.insert(oldDb.healthSamples, sample);
      },
      validateItems: (newDb) async {
        final meals = await newDb.select(newDb.mealEntries).get();
        expect(meals.single.day, '2026-11-22');
        expect(meals.single.portionUnit, isNull);
        expect(meals.single.oilLevel, isNull);
        final samples = await newDb.select(newDb.healthSamples).get();
        expect(samples.single.day, '2026-11-22');
        expect(await newDb.select(newDb.foods).get(), isEmpty);
        expect(await newDb.select(newDb.savedMeals).get(), isEmpty);
      },
    );
  });

  // v7 adds weekend flex to the goals, off on each of them, and rebuilds the
  // table for its limits. Old and active goals come through as they were,
  // and so do the rules that keep one active and its stamp moving forward.
  test('v6 to v7 keeps every goal, with weekend flex off', () async {
    const saved = 1795320000;
    v6.GoalsData goal(String id, {required int dirty, int? endedAt}) =>
        v6.GoalsData(
          dirty: dirty,
          id: id,
          goalType: 'lose_fat',
          targetWeightKg: 58,
          basisWeightKg: 63.9,
          caloriesKcal: 1461,
          proteinG: 115,
          carbsG: 159,
          fatG: 41,
          waterMl: 2240,
          steps: 9000,
          formulaVersion: 'v2',
          startedAt: saved,
          endedAt: endedAt,
          createdAt: saved,
          updatedAt: endedAt ?? saved,
          deletedAt: null,
        );
    final goals = [
      goal(
        '019a8c3e-6a00-7000-8000-000000000001',
        dirty: 0,
        endedAt: saved + 9,
      ),
      goal('019a8c3e-6a00-7000-8000-000000000002', dirty: 1),
    ];

    await verifier.testWithDataIntegrity(
      oldVersion: 6,
      newVersion: 7,
      createOld: v6.DatabaseAtV6.new,
      createNew: v7.DatabaseAtV7.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) => batch.insertAll(oldDb.goals, goals),
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.goals).get(), [
          for (final goal in goals)
            v7.GoalsData.fromJson({...goal.toJson(), 'weekdayCutKcal': null}),
        ]);
      },
    );
  });

  test('v8 to v9 keeps every reading, with no start on them', () async {
    const saved = 1795320000;
    v8.HealthSamplesData reading(
      String id,
      String metric,
      double value,
      String source,
    ) => v8.HealthSamplesData(
      dirty: 0,
      id: id,
      metric: metric,
      day: '2026-12-22',
      value: value,
      measuredAt: saved + 900,
      source: source,
      createdAt: saved,
      updatedAt: saved + 900,
      deletedAt: null,
    );
    final readings = [
      reading('019a8c3e-6a00-7000-8000-000000000001', 'steps', 4000, 'phone'),
      reading(
        '019a8c3e-6a00-7000-8000-000000000002',
        'water_ml',
        250,
        'manual',
      ),
    ];

    await verifier.testWithDataIntegrity(
      oldVersion: 8,
      newVersion: 9,
      createOld: v8.DatabaseAtV8.new,
      createNew: v9.DatabaseAtV9.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) =>
          batch.insertAll(oldDb.healthSamples, readings),
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.healthSamples).get(), [
          for (final reading in readings)
            v9.HealthSamplesData.fromJson({
              ...reading.toJson(),
              'startedAt': null,
            }),
        ]);
      },
    );
  });

  // Android can end the app at any moment, also in the middle of an upgrade.
  test('an upgrade that stops halfway leaves the diary as it was, and the '
      'next one goes through', () async {
    final schema = await verifier.schemaAt(6);
    final file = schema.rawDatabase;
    file
      ..execute(
        'INSERT INTO weight_logs (id, day, weight_kg, created_at, '
        "updated_at, dirty) VALUES ('w1', '2026-12-22', 70.5, 1, 1, 1)",
      )
      // In the way of the last step up, after the others have been done.
      ..execute('ALTER TABLE health_samples ADD COLUMN started_at INTEGER');
    int version() =>
        file.select('PRAGMA user_version').single.values.single! as int;
    List<Object?> goalColumns() => [
      for (final column in file.select('PRAGMA table_info(goals)'))
        column['name'],
    ];
    final before = goalColumns();

    final stopped = AppDatabase(schema.newConnection());
    await expectLater(
      stopped.select(stopped.weightLogs).get(),
      throwsA(anything),
    );
    await stopped.close();
    expect(version(), 6);
    expect(goalColumns(), before);

    file.execute('ALTER TABLE health_samples DROP COLUMN started_at');
    final db = AppDatabase(schema.newConnection());
    expect((await db.select(db.weightLogs).get()).single.weightKg, 70.5);
    expect(version(), db.schemaVersion);
    await db.close();
  });
}
