// Goes through the app like a monkey: random taps, double taps, drags, typing
// and back presses, on a phone whose storage is slow, until something throws.
//
//   flutter test test/monkey_test.dart
//   MONKEY_SEEDS=7,8,9 MONKEY_STEPS=400 flutter test test/monkey_test.dart
//
// A seed takes the same walk each time, so what it finds can be played again,
// and it says which steps led there. The usual run is short; after a big
// change, send a few dozen seeds.
import 'dart:io';
import 'dart:math' as math;

import 'package:aurafit/app.dart';
import 'package:aurafit/core/links.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/features/story/story_seen.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart'
    show
        ApplyInterceptor,
        BatchedStatements,
        DatabaseConnection,
        QueryExecutor,
        QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_harness.dart' show belongsTo, closeAfter, testNow;
import 'helpers/fake_account_service.dart';
import 'helpers/fake_sync_remote.dart';
import 'helpers/open_workout.dart';
import 'helpers/streak_days.dart';

final List<int> _seeds = [
  for (final seed in (Platform.environment['MONKEY_SEEDS'] ?? '1,2,3,4').split(
    ',',
  ))
    int.parse(seed),
];
final int _steps =
    int.tryParse(Platform.environment['MONKEY_STEPS'] ?? '') ?? 120;

const _screen = Size(411, 914);

void main() {
  for (final seed in _seeds) {
    testWidgets(
      'walk $seed',
      (tester) => _walk(tester, math.Random(seed), seed),
    );
  }
}

Future<void> _walk(WidgetTester tester, math.Random random, int seed) async {
  // Someone new, someone signed in, a plan from before Josh and Jeet, and
  // day 60 or, every other time, a day in Jeet's app.
  final (at, extra, days) = switch (seed % 4) {
    0 => (Routes.intro, null, 0),
    1 => (Routes.today, null, 12),
    2 => (Routes.intro, const StoryThen(Routes.today), 3),
    _ => (Routes.today, null, 60),
  };
  final took = <String>[];
  final clock = Clock(() => testNow.add(Duration(seconds: took.length)));
  await withClock(clock, () async {
    await _open(
      tester,
      at: at,
      extra: extra,
      days: days,
      signedIn: seed.isOdd,
      jeet: seed % 8 == 7,
    );
    while (took.length < _steps) {
      took.add(await _step(tester, random));
      // On for a moment, and now and then long enough for a scene to end.
      final frames = random.nextInt(12) == 0 ? 60 : 1 + random.nextInt(14);
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 33));
      }
      final error = tester.takeException();
      if (error != null) {
        fail('$error\n\nafter ${took.skip(took.length - 8).join('\n   -> ')}');
      }
    }
    await tester.pumpWidget(const SizedBox());
    // What's still being saved or synced goes on to its end: with 60 days of
    // logs that's hundreds of rows, on storage as slow as this.
    await tester.pump(const Duration(minutes: 5));
  });
}

final Finder _tappable = find.byWidgetPredicate(
  (w) => switch (w) {
    GestureDetector(:final onTap, :final onTapUp) =>
      onTap != null || onTapUp != null,
    InkResponse(:final onTap) => onTap != null,
    ButtonStyleButton(:final enabled) => enabled,
    TextField() || Checkbox() || Switch() => true,
    _ => false,
  },
);

/// Does something, and says what.
Future<String> _step(WidgetTester tester, math.Random random) async {
  final roll = random.nextInt(100);
  if (roll < 72) {
    final all = _tappable.hitTestable().evaluate().toList();
    if (all.isEmpty) return 'nothing to tap';
    final chosen = all[random.nextInt(all.length)];
    final box = chosen.renderObject! as RenderBox;
    final at = box.localToGlobal(box.size.center(Offset.zero));
    final what = 'tap "${_words(chosen) ?? chosen.widget.runtimeType}"';
    if (!(Offset.zero & _screen).contains(at)) return '$what, off the screen';
    await tester.tapAt(at);
    switch (random.nextInt(5)) {
      case 0:
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(at);
        return 'double $what';
      case 1:
        await tester.pump(const Duration(milliseconds: 50));
        await tester.binding.handlePopRoute();
        return '$what, then back';
    }
    return what;
  }
  if (roll < 80) {
    final at = Offset(
      random.nextDouble() * _screen.width,
      random.nextDouble() * _screen.height,
    );
    await tester.tapAt(at);
    return 'tap at ${at.dx.round()}, ${at.dy.round()}';
  }
  if (roll < 90) {
    final from = Offset(
      30 + random.nextDouble() * 350,
      150 + random.nextDouble() * 600,
    );
    final by = random.nextInt(4) == 0
        ? Offset((random.nextDouble() - 0.5) * 500, 0)
        : Offset(0, (random.nextDouble() - 0.55) * 900);
    await tester.dragFrom(from, by);
    return 'drag by ${by.dx.round()}, ${by.dy.round()}';
  }
  if (roll < 96) {
    await tester.binding.handlePopRoute();
    return 'back';
  }
  final fields = find.byType(TextField).hitTestable();
  if (fields.evaluate().isEmpty) return 'nowhere to type';
  const texts = [
    'egg', '', '123', '2 toast and dal', '0', '9999999', '☕', //
    'a@b.co', '1.5.2',
  ];
  final text = texts[random.nextInt(texts.length)];
  await tester.enterText(fields.first, text);
  return 'type "$text"';
}

/// The first words in [element].
String? _words(Element element) {
  String? found;
  void look(Element e) {
    if (found != null) return;
    if (e.widget case Text(:final data, :final textSpan)) {
      found = data ?? textSpan?.toPlainText();
    }
    e.visitChildren(look);
  }

  look(element);
  return found;
}

Future<void> _open(
  WidgetTester tester, {
  required String at,
  required Object? extra,
  required int days,
  required bool signedIn,
  required bool jeet,
}) async {
  SharedPreferences.setMockInitialValues({'handover_seen': jeet});
  tester.view
    ..physicalSize = _screen * 2.625
    ..devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  final storage = _SlowStorage();
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory().interceptWith(storage),
      closeStreamsSynchronously: true,
    ),
  );
  closeAfter(db);
  if (days > 0) await tester.runAsync(() => _seed(db, days));
  final accounts = FakeAccountService();
  if (signedIn) {
    const account = Account(id: 'email-1', email: 'p@example.com');
    accounts.signInAs(account);
    await tester.runAsync(() => belongsTo(db, account));
  }
  storage.slow = true;

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        accountServiceProvider.overrideWithValue(accounts),
        syncRemoteProvider.overrideWithValue(FakeSyncRemote()),
        openLinkProvider.overrideWithValue((_) async {}),
      ],
      child: AuraApp(startAt: at, startExtra: extra),
    ),
  );
}

/// A plan, a meal on each of the last [days] days, and a streak that long.
/// Before day 60 today isn't in it yet, so it can come to count, and there's a
/// workout they were in the middle of.
Future<void> _seed(AppDatabase db, int days) async {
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
  final log = LogRepository(db);
  final short = days < 60 ? 1 : 0;
  await logStreak(
    db,
    last: DateTime(testNow.year, testNow.month, testNow.day - short),
    days: days - short,
  );
  for (var i = 0; i < days; i++) {
    await log.logEntry(
      NewMealEntry(
        name: 'Toast',
        meal: Meal.breakfast,
        day: DateTime(testNow.year, testNow.month, testNow.day - i),
        grams: 60,
        kcal: 150,
        proteinG: 6,
        carbsG: 28,
        fatG: 2,
        source: EntrySource.search,
      ),
    );
  }
  if (days < 60) await leaveWorkoutOpen(db, testNow);
}

/// Storage as slow as a busy phone's: most of what goes wrong does so while
/// something is still being saved.
class _SlowStorage extends QueryInterceptor {
  bool slow = false;

  Future<T> _after<T>(int ms, Future<T> Function() work) async {
    if (slow) await Future<void>.delayed(Duration(milliseconds: ms));
    return work();
  }

  @override
  Future<int> runInsert(QueryExecutor db, String sql, List<Object?> args) =>
      _after(140, () => db.runInsert(sql, args));

  @override
  Future<int> runUpdate(QueryExecutor db, String sql, List<Object?> args) =>
      _after(140, () => db.runUpdate(sql, args));

  @override
  Future<int> runDelete(QueryExecutor db, String sql, List<Object?> args) =>
      _after(140, () => db.runDelete(sql, args));

  @override
  Future<void> runBatched(QueryExecutor db, BatchedStatements statements) =>
      _after(140, () => db.runBatched(statements));

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor db,
    String sql,
    List<Object?> args,
  ) => _after(25, () => db.runSelect(sql, args));
}
