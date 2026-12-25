import 'dart:convert';
import 'dart:math' as math;

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/db/converters.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/services/workouts.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

/// One set as done: reps (or seconds held), the weight, and whether it was
/// finished.
@immutable
class LoggedSet {
  const LoggedSet({
    required this.exercise,
    this.reps,
    this.kg,
    this.seconds,
    this.done = false,
  });

  /// The most sets one workout holds, as the server's limits have it.
  static const most = 200;

  /// Reads a set as saved, or null when it isn't one. What's saved can come
  /// from a backup file or another phone, so nothing in it is taken on trust.
  static LoggedSet? tryParse(Object? json) {
    if (json is! Map) return null;
    final exercise = json['exercise'];
    final reps = json['reps'];
    final kg = json['kg'];
    final seconds = json['seconds'];
    final done = json['done'] ?? false;
    if (exercise is! String || exercise.isEmpty || exercise.length > 60) {
      return null;
    }
    if (!_upTo(1000, reps) || !_upTo(1000, kg) || !_upTo(86400, seconds)) {
      return null;
    }
    // It's done for reps or for a time.
    if ((reps == null && seconds == null) || done is! bool) return null;
    return LoggedSet(
      exercise: exercise,
      reps: (reps as num?)?.toInt(),
      kg: (kg as num?)?.toDouble(),
      seconds: (seconds as num?)?.toInt(),
      done: done,
    );
  }

  static bool _upTo(num most, Object? value) =>
      value == null || (value is num && value >= 0 && value <= most);

  final String exercise;
  final int? reps;
  final double? kg;
  final int? seconds;
  final bool done;

  LoggedSet copyWith({int? reps, double? kg, int? seconds, bool? done}) =>
      LoggedSet(
        exercise: exercise,
        reps: reps ?? this.reps,
        kg: kg ?? this.kg,
        seconds: seconds ?? this.seconds,
        done: done ?? this.done,
      );

  Map<String, Object?> toJson() => {
    'exercise': exercise,
    'reps': reps,
    'kg': kg,
    'seconds': seconds,
    'done': done,
  };
}

/// The sets stored with a session, with null for each that can't be read.
List<LoggedSet?> _stored(WorkoutSessionRow row) {
  try {
    if (jsonDecode(row.sets) case final List<Object?> items) {
      return [for (final item in items) LoggedSet.tryParse(item)];
    }
  } on FormatException {
    // Not even JSON.
  }
  return const [null];
}

/// The sets stored with a session. One that can't be read is left out: a
/// broken set mustn't keep anyone from their next workout.
List<LoggedSet> setsOf(WorkoutSessionRow row) => [
  for (final set in _stored(row)) ?set,
];

/// The last time an exercise was done: the sets that were finished, and
/// whether those were [all] it was planned with that day.
@immutable
class LastTime {
  const LastTime(this.sets, {required this.all});

  /// Never done yet.
  static const never = LastTime([], all: false);

  final List<LoggedSet> sets;
  final bool all;

  /// Whether [exercise] can go up a step in weight (double progression):
  /// every set planned was done, with a weight, to the top of the range. One
  /// set of three says nothing about the other two.
  bool readyForMore(Exercise exercise) =>
      all &&
      sets.isNotEmpty &&
      exercise.weighted &&
      exercise.seconds == null &&
      sets.every((s) => (s.reps ?? 0) >= exercise.reps.$2 && (s.kg ?? 0) > 0);
}

/// A workout under way: what it holds, what's done, and where they were.
@immutable
class WorkoutDraft {
  const WorkoutDraft({
    required this.sessionId,
    required this.workout,
    required this.sets,
    required this.startedAt,
    required this.updatedAt,
    this.goUp = const {},
    this.at = 0,
    this.away = Duration.zero,
    this.restUntil,
    this.restFor = Duration.zero,
  });

  /// Reads [row], or null when it's broken, or has an exercise this build
  /// doesn't know.
  static WorkoutDraft? fromRow(WorkoutDraftRow row) {
    try {
      final json = jsonDecode(row.state) as Map<String, Object?>;
      final exercises = [
        for (final item in json['exercises']! as List<Object?>)
          (item! as Map).cast<String, Object?>(),
      ];
      final sets = [
        for (final item in exercises)
          [
            for (final set in item['sets']! as List<Object?>)
              LoggedSet.tryParse(set)!,
          ],
      ];
      if (sets.isEmpty || sets.any((of) => of.isEmpty)) return null;
      return WorkoutDraft(
        sessionId: row.sessionId,
        workout: PlannedWorkout(
          key: json['key']! as String,
          title: json['title']! as String,
          edited: json['edited'] == true,
          exercises: [
            for (final (i, item) in exercises.indexed)
              PlannedExercise(
                exercise: exerciseLibrary[item['id']]!,
                sets: sets[i].length,
                restSeconds: item['rest']! as int,
              ),
          ],
        ),
        sets: sets,
        startedAt: row.startedAt,
        updatedAt: row.updatedAt,
        goUp: {
          for (final (i, item) in exercises.indexed)
            if (item['up'] == true) i,
        },
        at: (json['at']! as int).clamp(0, sets.length - 1),
        away: Duration(seconds: json['away_s']! as int),
        restUntil: switch (json['rest_until_ms']) {
          final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
          _ => null,
        },
        restFor: Duration(milliseconds: json['rest_for_ms']! as int),
      );
    } on Object {
      return null;
    }
  }

  String get _state => jsonEncode({
    'key': workout.key,
    'title': workout.title,
    'edited': workout.edited,
    'exercises': [
      for (final (i, planned) in workout.exercises.indexed)
        {
          'id': planned.exercise.id,
          'rest': planned.restSeconds,
          'up': goUp.contains(i),
          'sets': [for (final set in sets[i]) set.toJson()],
        },
    ],
    'at': at,
    'away_s': away.inSeconds,
    'rest_until_ms': restUntil?.millisecondsSinceEpoch,
    'rest_for_ms': restFor.inMilliseconds,
  });

  /// The id it's saved under in the end.
  final String sessionId;
  final PlannedWorkout workout;

  /// The sets of each exercise, in order.
  final List<List<LoggedSet>> sets;
  final DateTime startedAt;

  /// The last set or change.
  final DateTime updatedAt;

  /// Exercises whose weight went up a step from last time.
  final Set<int> goUp;

  /// The exercise on show.
  final int at;

  /// How long of it the app was closed for long, which wasn't training.
  final Duration away;

  /// When the rest they were in is over, and how long it is in all.
  final DateTime? restUntil;
  final Duration restFor;

  int get done =>
      sets.fold(0, (sum, of) => sum + of.where((s) => s.done).length);
  int get total => sets.fold(0, (sum, of) => sum + of.length);

  /// A gap longer than this isn't a rest, or a long walk on the treadmill:
  /// they'd stopped, and came back to it.
  static const _longestGap = Duration(hours: 1);

  /// [away], carried on with [now].
  Duration awayBy(DateTime now) {
    final gap = now.difference(updatedAt);
    return gap > _longestGap ? away + gap : away;
  }
}

/// Workouts done, on this phone first and synced like everything else, and
/// the one under way, which stays here.
class WorkoutRepository {
  WorkoutRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  /// An id for a workout that starts now.
  static String newId() => _uuid.v7();

  /// Saves a workout done on [day], and returns its id. With an [id], it's
  /// that workout however often it's saved, and the draft of it goes in the
  /// same moment. It ended at [finishedAt], or now, and [away] of it wasn't
  /// training.
  Future<String> saveSession({
    required DateTime day,
    required String workoutKey,
    required String title,
    required List<LoggedSet> sets,
    required DateTime startedAt,
    String? id,
    DateTime? finishedAt,
    Duration away = Duration.zero,
  }) => _db.transaction(() async {
    final now = clock.now();
    final end = finishedAt ?? now;
    final sessionId = id ?? newId();
    final row = WorkoutSessionsCompanion(
      id: Value(sessionId),
      day: Value(diaryDay(day)),
      workoutKey: Value(workoutKey),
      title: Value(title),
      sets: Value(jsonEncode([for (final s in sets) s.toJson()])),
      setsDone: Value(
        math.min(sets.where((s) => s.done).length, LoggedSet.most),
      ),
      setsPlanned: Value(math.min(sets.length, LoggedSet.most)),
      durationMin: Value(minutesOf(startedAt, end, away: away)),
      startedAt: Value(startedAt),
      finishedAt: Value(end),
      updatedAt: Value(now),
      deletedAt: const Value(null),
      dirty: const Value(true),
    );
    // Saved already: the first try went through after all.
    final again = await (_db.update(
      _db.workoutSessions,
    )..where((w) => w.id.equals(sessionId))).write(row);
    if (again == 0) {
      await _db
          .into(_db.workoutSessions)
          .insert(row.copyWith(createdAt: Value(now)));
    }
    await _dropDraft(sessionId);
    return sessionId;
  });

  /// The whole minutes of a workout from [start] to [end].
  static int minutesOf(
    DateTime start,
    DateTime end, {
    Duration away = Duration.zero,
  }) => (end.difference(start) - away).inMinutes.clamp(0, 600);

  /// Saves a workout left unfinished with what's done of it, as if it had
  /// ended with the last set.
  Future<void> saveDraftAsDone(WorkoutDraft draft) => saveSession(
    id: draft.sessionId,
    day: draft.updatedAt,
    workoutKey: draft.workout.key,
    title: draft.workout.title,
    sets: [for (final of in draft.sets) ...of],
    startedAt: draft.startedAt,
    finishedAt: draft.updatedAt,
    away: draft.away,
  );

  /// Keeps the workout under way, over the one before.
  Future<void> saveDraft(WorkoutDraft draft) =>
      _db.into(_db.workoutDrafts).insertOnConflictUpdate(_draftRow(draft));

  /// Undo for one that was dropped. A workout started since then stays.
  Future<void> bringBackDraft(WorkoutDraft draft) => _db
      .into(_db.workoutDrafts)
      .insert(_draftRow(draft), mode: InsertMode.insertOrIgnore);

  WorkoutDraftsCompanion _draftRow(WorkoutDraft draft) =>
      WorkoutDraftsCompanion.insert(
        id: const Value(1),
        sessionId: draft.sessionId,
        state: draft._state,
        startedAt: draft.startedAt,
        updatedAt: draft.updatedAt,
      );

  /// Drops the draft of the workout [sessionId]. Another one's stays.
  Future<void> dropDraft(String sessionId) => _dropDraft(sessionId);

  Future<void> _dropDraft(String sessionId) => (_db.delete(
    _db.workoutDrafts,
  )..where((d) => d.sessionId.equals(sessionId))).go();

  /// The workout under way or left unfinished.
  Stream<WorkoutDraft?> watchDraft() => _draft().watchSingleOrNull().map(_read);

  Future<WorkoutDraft?> draft() async =>
      _read(await _draft().getSingleOrNull());

  SimpleSelectStatement<$WorkoutDraftsTable, WorkoutDraftRow> _draft() =>
      _db.select(_db.workoutDrafts);

  static WorkoutDraft? _read(WorkoutDraftRow? row) =>
      row == null ? null : WorkoutDraft.fromRow(row);

  /// Takes a workout off the log, with Undo.
  Future<UndoAction> deleteSession(WorkoutSessionRow row) async {
    Future<void> mark(DateTime? deletedAt) async {
      final at = clock.now();
      await (_db.update(
        _db.workoutSessions,
      )..where((w) => w.id.equals(row.id))).write(
        WorkoutSessionsCompanion(
          deletedAt: Value(deletedAt),
          updatedAt: Value(at),
          dirty: const Value(true),
        ),
      );
    }

    await mark(clock.now());
    return UndoAction(
      message: 'Removed ${row.title.toLowerCase()}',
      undo: () => mark(null),
    );
  }

  /// Workouts on the days from [from] to [to], both included.
  Stream<List<WorkoutSessionRow>> watchBetween(DateTime from, DateTime to) {
    const dates = DateConverter();
    return (_db.select(_db.workoutSessions)
          ..where(
            (w) =>
                w.deletedAt.isNull() &
                w.day.isBiggerOrEqualValue(dates.toSql(diaryDay(from))) &
                w.day.isSmallerOrEqualValue(dates.toSql(diaryDay(to))),
          )
          ..orderBy([(w) => OrderingTerm.asc(w.startedAt)]))
        .watch();
  }

  /// Every diary day with a workout, for the calendar.
  Stream<Set<DateTime>> watchWorkoutDays() {
    final day = _db.workoutSessions.day;
    final query = _db.selectOnly(_db.workoutSessions, distinct: true)
      ..addColumns([day])
      ..where(_db.workoutSessions.deletedAt.isNull());
    return query.watch().map(
      (rows) => {for (final row in rows) row.readWithConverter(day)!},
    );
  }

  /// The last workout that had [exercise], to start the next one from.
  Future<LastTime> lastTime(String exercise) async {
    final recent =
        await (_db.select(_db.workoutSessions)
              ..where((w) => w.deletedAt.isNull())
              ..orderBy([(w) => OrderingTerm.desc(w.startedAt)])
              ..limit(30))
            .get();
    for (final row in recent) {
      final stored = _stored(row);
      final planned = [
        for (final set in stored)
          if (set != null && set.exercise == exercise) set,
      ];
      final done = [
        for (final set in planned)
          if (set.done) set,
      ];
      if (done.isEmpty) continue;
      return LastTime(
        done,
        // A set that can't be read may have been one of these.
        all: done.length == planned.length && !stored.contains(null),
      );
    }
    return LastTime.never;
  }
}
