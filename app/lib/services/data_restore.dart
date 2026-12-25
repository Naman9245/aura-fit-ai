import 'dart:convert';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/db/converters.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// The file isn't an AURA FIT AI export.
class NotABackupException implements Exception {
  const NotABackupException();
}

/// The file holds more than any diary could.
class BackupTooBigException implements Exception {
  const BackupTooBigException();
}

/// What a restore added.
@immutable
class RestoreReport {
  const RestoreReport({
    required this.meals,
    required this.weighIns,
    required this.workouts,
    required this.savedMeals,
    required this.other,
    required this.alreadyHere,
    required this.unreadableWorkouts,
    required this.profile,
  });

  final int meals;
  final int weighIns;
  final int workouts;
  final int savedMeals;

  /// Goals, water and steps.
  final int other;

  /// Rows skipped: already on this phone, or clashing with what is.
  final int alreadyHere;

  /// Workouts left out: what the file says of them makes no sense, like a
  /// set with no exercise.
  final int unreadableWorkouts;

  /// The profile came from the backup: there wasn't one here.
  final bool profile;

  int get added => meals + weighIns + workouts + savedMeals + other;

  /// "Added 412 meals, 30 weigh-ins and 6 workouts."
  String get summary {
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    final parts = [
      if (meals > 0) count(meals, 'meal', 'meals'),
      if (weighIns > 0) count(weighIns, 'weigh-in', 'weigh-ins'),
      if (workouts > 0) count(workouts, 'workout', 'workouts'),
      if (savedMeals > 0) count(savedMeals, 'saved meal', 'saved meals'),
      if (other > 0) count(other, 'other entry', 'other entries'),
    ];
    final added = switch (parts.length) {
      0 => 'Nothing new to add',
      1 => 'Added ${parts.single}',
      _ => 'Added ${parts.take(parts.length - 1).join(', ')} and ${parts.last}',
    };
    final skipped = alreadyHere == 0
        ? ''
        : ' ${count(alreadyHere, 'was', 'were')} already on this phone.';
    final broken = switch (unreadableWorkouts) {
      0 => '',
      1 => ' 1 workout in the file is damaged, so it was left out.',
      final n => ' $n workouts in the file are damaged, so they were left out.',
    };
    return '$added.$skipped$broken'.replaceFirst('1 was', '1 entry was');
  }
}

/// Puts an AURA FIT AI export (the JSON from "Export my data") back on this
/// phone. It only adds: nothing here is replaced, so restoring the same file
/// twice adds nothing the second time. What clashes with this phone is
/// skipped: a second weigh-in on a day, a second active goal, or steps for
/// a day that has them. Everything added is marked to go to the account.
class DataRestorer {
  const DataRestorer(this._db);

  final AppDatabase _db;
  static const _dates = DateConverter();

  /// The most rows a file may hold: thirty years of a very full diary.
  static const maxRows = 250000;

  Future<RestoreReport> restore(String text) async {
    final Map<String, Object?> json;
    try {
      json = jsonDecode(text) as Map<String, Object?>;
    } on Object {
      throw const NotABackupException();
    }
    if (json['app'] != 'AURA FIT AI') throw const NotABackupException();
    final size = json.values.fold(
      0,
      (sum, rows) => sum + (rows is List<Object?> ? rows.length : 0),
    );
    if (size > maxRows) throw const BackupTooBigException();
    final exportedAt =
        DateTime.tryParse(json['exported_at'] as String? ?? '') ??
        clock.now().toUtc();

    var meals = 0;
    var weighIns = 0;
    var workouts = 0;
    var savedMeals = 0;
    var other = 0;
    var alreadyHere = 0;
    var unreadableWorkouts = 0;
    var profile = false;

    List<Map<String, Object?>> rows(String key) => [
      for (final row in (json[key] as List<Object?>?) ?? const [])
        if (row is Map<String, Object?>) row,
    ];

    // One row at a time, so a row this phone can't take (a value out of
    // range, an option a newer app wrote) is skipped, not the whole file.
    Future<bool> add(Future<void> Function() insert) async {
      try {
        await insert();
        return true;
      } on Object {
        alreadyHere++;
        return false;
      }
    }

    await _db.transaction(() async {
      // The profile: kept as it is here; a missing one comes from the
      // backup, and so do training choices this phone doesn't have yet.
      final backupProfile = json['profile'];
      final here = await _db.select(_db.profiles).getSingleOrNull();
      if (backupProfile is Map<String, Object?>) {
        if (here == null) {
          profile = await add(
            () => _db
                .into(_db.profiles)
                .insert(_profile(backupProfile, exportedAt)),
          );
        } else {
          await add(
            () => (_db.update(_db.profiles)).write(
              ProfilesCompanion(
                trainingPlace: here.trainingPlace == null
                    ? Value(
                        _option(
                          TrainingPlace.values,
                          backupProfile['training_place'],
                        ),
                      )
                    : const Value.absent(),
                experience: here.experience == null
                    ? Value(
                        _option(Experience.values, backupProfile['experience']),
                      )
                    : const Value.absent(),
                trainingDays: here.trainingDays == null
                    ? Value(backupProfile['training_days'] as int?)
                    : const Value.absent(),
                routine: here.routine == null
                    ? Value(backupProfile['routine'] as String?)
                    : const Value.absent(),
                updatedAt: Value(clock.now()),
                dirty: const Value(true),
              ),
            ),
          );
        }
      }

      // Goals: the history comes back. The backup's active goal comes back
      // as ended when this phone has its own, from when that one started.
      final activeHere =
          await (_db.select(_db.goals)
                ..where((g) => g.endedAt.isNull() & g.deletedAt.isNull()))
              .getSingleOrNull();
      for (final g in rows('goals')) {
        final id = g['id'] as String?;
        if (id == null || await _has(_db.goals, id)) {
          alreadyHere++;
          continue;
        }
        final startedAt = DateTime.parse(g['started_at']! as String);
        var endedAt = _time(g['ended_at']);
        if (endedAt == null && activeHere != null) {
          if (!startedAt.isBefore(activeHere.startedAt)) {
            alreadyHere++;
            continue;
          }
          endedAt = activeHere.startedAt;
        }
        if (await add(
          () => _db
              .into(_db.goals)
              .insert(
                GoalsCompanion.insert(
                  id: id,
                  goalType: parseOption(
                    GoalType.values,
                    g['goal_type']! as String,
                  ),
                  targetWeightKg: Value(_real(g['target_weight_kg'])),
                  basisWeightKg: _real(g['basis_weight_kg'])!,
                  caloriesKcal: g['calories_kcal']! as int,
                  proteinG: g['protein_g']! as int,
                  carbsG: g['carbs_g']! as int,
                  fatG: g['fat_g']! as int,
                  waterMl: g['water_ml']! as int,
                  steps: g['steps']! as int,
                  formulaVersion: g['formula_version']! as String,
                  // Exports from before weekend flex don't have it: off.
                  weekdayCutKcal: Value(g['weekday_cut_kcal'] as int?),
                  startedAt: startedAt,
                  endedAt: Value(endedAt),
                  createdAt: exportedAt,
                  updatedAt: exportedAt,
                ),
              ),
        )) {
          other++;
        }
      }

      // Weigh-ins: one a day, so a day this phone already has stays.
      for (final w in rows('weight_logs')) {
        final id = w['id'] as String?;
        final day = _day(w['day']);
        if (id == null ||
            day == null ||
            await _has(_db.weightLogs, id) ||
            await _liveOn(_db.weightLogs, day)) {
          alreadyHere++;
          continue;
        }
        if (await add(
          () => _db
              .into(_db.weightLogs)
              .insert(
                WeightLogsCompanion.insert(
                  id: id,
                  day: day,
                  weightKg: _real(w['weight_kg'])!,
                  createdAt: exportedAt,
                  updatedAt: exportedAt,
                ),
              ),
        )) {
          weighIns++;
        }
      }

      for (final m in rows('meal_entries')) {
        final id = m['id'] as String?;
        if (id == null || await _has(_db.mealEntries, id)) {
          alreadyHere++;
          continue;
        }
        if (await add(
          () => _db
              .into(_db.mealEntries)
              .insert(
                MealEntriesCompanion.insert(
                  id: id,
                  foodId: Value(m['food_id'] as String?),
                  name: m['name']! as String,
                  meal: parseOption(Meal.values, m['meal']! as String),
                  day: _day(m['day'])!,
                  portionUnit: Value(m['portion_unit'] as String?),
                  portionCount: Value(_real(m['portion_count'])),
                  oilLevel: Value(_option(OilLevel.values, m['oil_level'])),
                  grams: _real(m['grams'])!,
                  kcal: _real(m['kcal'])!,
                  proteinG: _real(m['protein_g'])!,
                  carbsG: _real(m['carbs_g'])!,
                  fatG: _real(m['fat_g'])!,
                  eatenAt: DateTime.parse(m['eaten_at']! as String),
                  source: parseOption(
                    EntrySource.values,
                    m['source']! as String,
                  ),
                  createdAt: exportedAt,
                  updatedAt: exportedAt,
                ),
              ),
        )) {
          meals++;
        }
      }

      for (final sm in rows('saved_meals')) {
        final id = sm['id'] as String?;
        if (id == null || await _has(_db.savedMeals, id)) {
          alreadyHere++;
          continue;
        }
        final items = [
          for (final item in (sm['items'] as List<Object?>?) ?? const [])
            if (item is Map<String, Object?>) item,
        ];
        // A saved meal comes back whole, with its items, or not at all.
        if (await add(
          () => _db.transaction(() async {
            await _db
                .into(_db.savedMeals)
                .insert(
                  SavedMealsCompanion.insert(
                    id: id,
                    name: sm['name']! as String,
                    createdAt: exportedAt,
                    updatedAt: exportedAt,
                  ),
                );
            for (final (order, item) in items.indexed) {
              await _db
                  .into(_db.savedMealItems)
                  .insert(
                    SavedMealItemsCompanion.insert(
                      id: item['id']! as String,
                      savedMealId: id,
                      foodId: Value(item['food_id'] as String?),
                      name: item['name']! as String,
                      portionUnit: Value(item['portion_unit'] as String?),
                      portionCount: Value(_real(item['portion_count'])),
                      oilLevel: Value(
                        _option(OilLevel.values, item['oil_level']),
                      ),
                      grams: _real(item['grams'])!,
                      kcal: _real(item['kcal'])!,
                      proteinG: _real(item['protein_g'])!,
                      carbsG: _real(item['carbs_g'])!,
                      fatG: _real(item['fat_g'])!,
                      sortOrder: Value(order),
                      createdAt: exportedAt,
                      updatedAt: exportedAt,
                    ),
                  );
            }
          }),
        )) {
          savedMeals++;
        }
      }

      // Water and steps. A day's steps are worked out from all its readings,
      // so for a day this phone already had some, the backup's stay out.
      final hadSteps = <DateTime, bool>{};
      for (final h in rows('health_samples')) {
        final id = h['id'] as String?;
        final day = _day(h['day']);
        final metric = _option(HealthMetric.values, h['metric']);
        if (id == null ||
            day == null ||
            metric == null ||
            await _has(_db.healthSamples, id) ||
            (metric == HealthMetric.steps &&
                (hadSteps[day] ??= await _stepsOn(day)))) {
          alreadyHere++;
          continue;
        }
        if (await add(
          () => _db
              .into(_db.healthSamples)
              .insert(
                HealthSamplesCompanion.insert(
                  id: id,
                  metric: metric,
                  day: day,
                  value: _real(h['value'])!,
                  startedAt: Value(_time(h['started_at'])),
                  measuredAt: DateTime.parse(h['measured_at']! as String),
                  source: parseOption(
                    SampleSource.values,
                    h['source']! as String,
                  ),
                  createdAt: exportedAt,
                  updatedAt: exportedAt,
                ),
              ),
        )) {
          other++;
        }
      }

      for (final w in rows('workouts')) {
        final startedAt = _time(w['started_at']);
        final sets = _sets(w['sets']);
        if (startedAt == null || sets == null || w['id'] is! String?) {
          unreadableWorkouts++;
          continue;
        }
        // Exports before workouts carried an id: one made from when it
        // started, the same every time, so restoring twice adds it once.
        final id =
            w['id'] as String? ??
            const Uuid().v5(Namespace.url.value, 'aurafit:workout:$startedAt');
        if (await _has(_db.workoutSessions, id)) {
          alreadyHere++;
          continue;
        }
        final before = alreadyHere;
        if (await add(
          () => _db
              .into(_db.workoutSessions)
              .insert(
                WorkoutSessionsCompanion.insert(
                  id: id,
                  day: _day(w['day'])!,
                  workoutKey: w['workout']! as String,
                  title: w['title']! as String,
                  sets: Value(jsonEncode(w['sets'] ?? const [])),
                  // The sets themselves say it best, when they're there.
                  setsDone: sets.isEmpty
                      ? w['sets_done']! as int
                      : sets.where((s) => s.done).length,
                  setsPlanned: sets.isEmpty
                      ? w['sets_planned']! as int
                      : sets.length,
                  durationMin: Value(w['duration_min'] as int?),
                  startedAt: startedAt,
                  finishedAt: Value(_time(w['finished_at'])),
                  createdAt: exportedAt,
                  updatedAt: exportedAt,
                ),
              ),
        )) {
          workouts++;
        } else {
          // Not one that's here: that was looked at first.
          alreadyHere = before;
          unreadableWorkouts++;
        }
      }
    });

    return RestoreReport(
      meals: meals,
      weighIns: weighIns,
      workouts: workouts,
      savedMeals: savedMeals,
      other: other,
      alreadyHere: alreadyHere,
      unreadableWorkouts: unreadableWorkouts,
      profile: profile,
    );
  }

  /// The sets of a workout in the file, or null when any of them is broken:
  /// without it, the workout would say something that didn't happen.
  static List<LoggedSet>? _sets(Object? value) {
    if (value == null) return const [];
    if (value is! List<Object?> || value.length > LoggedSet.most) return null;
    final sets = [for (final item in value) ?LoggedSet.tryParse(item)];
    return sets.length == value.length ? sets : null;
  }

  ProfilesCompanion _profile(Map<String, Object?> p, DateTime exportedAt) =>
      ProfilesCompanion.insert(
        birthDate: _day(p['birth_date'])!,
        sex: Value(_option(Sex.values, p['sex'])),
        heightCm: _real(p['height_cm'])!,
        activityLevel: parseOption(
          ActivityLevel.values,
          p['activity_level']! as String,
        ),
        dietType: Value(_option(DietType.values, p['diet_type'])),
        trainingPlace: Value(
          _option(TrainingPlace.values, p['training_place']),
        ),
        experience: Value(_option(Experience.values, p['experience'])),
        trainingDays: Value(p['training_days'] as int?),
        routine: Value(p['routine'] as String?),
        createdAt: _time(p['created_at']) ?? exportedAt,
        updatedAt: exportedAt,
      );

  Future<bool> _has(TableInfo<Table, Object?> table, String id) async {
    final idColumn = table.columnsByName['id']! as GeneratedColumn<String>;
    final found =
        await (_db.selectOnly(table)
              ..addColumns([idColumn])
              ..where(idColumn.equals(id)))
            .getSingleOrNull();
    return found != null;
  }

  Future<bool> _liveOn(TableInfo<Table, Object?> table, DateTime day) async {
    final dayColumn = table.columnsByName['day']! as GeneratedColumn<String>;
    final deleted =
        table.columnsByName['deleted_at']! as GeneratedColumn<DateTime>;
    final found =
        await (_db.selectOnly(table)
              ..addColumns([dayColumn])
              ..where(dayColumn.equals(_dates.toSql(day)) & deleted.isNull())
              ..limit(1))
            .getSingleOrNull();
    return found != null;
  }

  Future<bool> _stepsOn(DateTime day) async {
    final found =
        await (_db.select(_db.healthSamples)
              ..where(
                (s) =>
                    s.day.equalsValue(day) &
                    s.metric.equalsValue(HealthMetric.steps) &
                    s.deletedAt.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    return found != null;
  }

  static T? _option<T extends StoredOption>(List<T> values, Object? storage) =>
      storage is String ? parseOption(values, storage) : null;

  static double? _real(Object? value) => (value as num?)?.toDouble();

  static DateTime? _day(Object? value) =>
      value is String ? _dates.fromSql(value) : null;

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;
}

final dataRestorerProvider = Provider<DataRestorer>(
  (ref) => DataRestorer(ref.watch(appDatabaseProvider)),
);

/// Picks a file with the phone's own file picker and reads it as text.
abstract interface class FilePicking {
  /// The text of the picked file, or null when none was picked.
  Future<String?> pickText();
}

class PhoneFilePicking implements FilePicking {
  const PhoneFilePicking();

  static const _channel = MethodChannel('com.naman9245.aurafit/files');

  @override
  Future<String?> pickText() async {
    final file = await _channel.invokeMethod<Uint8List>('pickFile');
    // Bytes that aren't text make a file that isn't a backup, not an error.
    return file == null ? null : utf8.decode(file, allowMalformed: true);
  }
}

final filePickingProvider = Provider<FilePicking>(
  (ref) => const PhoneFilePicking(),
);
