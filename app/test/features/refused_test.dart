import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/sync/refused_changes.dart';
import 'package:aurafit/data/sync/sync_engine.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_account_service.dart';
import '../helpers/fake_sync_remote.dart';

const _priya = Account(id: 'email-1', email: 'priya@example.com');

NewMealEntry _meal(String name, double kcal) => NewMealEntry(
  name: name,
  meal: Meal.breakfast,
  day: testNow,
  portionUnit: 'katori',
  portionCount: 2,
  grams: 300,
  kcal: kcal,
  proteinG: 10,
  carbsG: 40,
  fatG: 5,
  source: EntrySource.search,
);

/// What the account wouldn't take has to be seen, and has to have a way out.
void main() {
  late FakeAccountService accounts;
  late FakeSyncRemote remote;
  late DateTime now;

  setUp(() {
    accounts = FakeAccountService()..signInAs(_priya);
    now = testNow;
    // The server's limit is lower than this phone's.
    remote = FakeSyncRemote()
      ..refuse = (table, row) =>
          table == 'meal_entries' && (row['kcal']! as num) > 900;
  });

  Future<void> tap(WidgetTester tester, String text) async {
    // An edit is newer than what it edits.
    now = now.add(const Duration(seconds: 10));
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<AppDatabase> openRefused(WidgetTester tester) async {
    final db = await pumpAura(
      tester,
      startAt: Routes.targets,
      seedDb: (db) async {
        await ProfileRepository(db).saveProfile(
          ProfileAnswers(
            goal: GoalType.loseFat,
            birthDate: DateTime(1996, 5, 10),
            sex: Sex.female,
            heightCm: 155,
            weightKg: 50,
            activity: ActivityLevel.sedentary,
          ),
        );
        await LogRepository(db).logEntry(_meal('Poha', 240));
        await LogRepository(db).logEntry(_meal('Dal', 1200));
      },
      accounts: accounts,
      remote: remote,
      still: true,
    );
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    // The rest of the batch arrived.
    expect(remote.rows('meal_entries').values.single['name'], 'Poha');
    await tester.tap(find.byTooltip('Account: 1 entry isn’t saved in it'));
    await tester.pumpAndSettle();
    await tap(tester, '1 entry isn’t in your account');
    expect(find.text('Not in your account'), findsOneWidget);
    expect(find.text('Dal'), findsOneWidget);
    expect(find.text(whyRefused('23514')), findsOneWidget);
    return db;
  }

  Future<void> inTime(Future<void> Function() body) =>
      withClock(Clock(() => now), body);

  testWidgets('editing it clears it', (tester) async {
    await inTime(() async {
      await openRefused(tester);
      final pushes = remote.pushes;
      await tester.pump(const Duration(minutes: 2));
      expect(remote.pushes, pushes, reason: 'unchanged, it isn’t sent again');

      await tap(tester, 'Edit');
      expect(find.text('Dal'), findsWidgets);
      await tap(tester, 'Dinner');
      remote.refuse = null;
      await tap(tester, 'Save changes');
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      expect(remote.rows('meal_entries'), hasLength(2));
      expect(find.text('Nothing is stuck here any more.'), findsOneWidget);
      await tap(tester, 'Done');
      expect(find.textContaining('in your account'), findsNothing);
      expect(find.textContaining('Everything is saved'), findsOneWidget);
    });
  });

  testWidgets('trying again says how it went', (tester) async {
    await inTime(() async {
      await openRefused(tester);
      await tap(tester, 'Try again');
      expect(find.text('Your account still won’t take it.'), findsOneWidget);

      remote.offline = true;
      await tap(tester, 'Try again');
      expect(find.textContaining('Couldn’t reach'), findsOneWidget);
      expect(find.text('Dal'), findsOneWidget);

      remote
        ..offline = false
        ..refuse = null;
      await tap(tester, 'Try again');
      await tester.pumpAndSettle();
      expect(find.text('Dal'), findsNothing);
      expect(remote.rows('meal_entries'), hasLength(2));
    });
  });

  testWidgets('removing it asks first, then lets go of it', (tester) async {
    await inTime(() async {
      final db = await openRefused(tester);
      await tap(tester, 'Remove');
      await tap(tester, 'Keep it');
      expect(find.text('Dal'), findsOneWidget);

      await tap(tester, 'Remove');
      await tap(tester, 'Remove');
      await tester.pumpAndSettle();
      expect(find.text('Nothing is stuck here any more.'), findsOneWidget);
      final waiting = await tester.runAsync(
        () => SyncEngine.watchWaiting(db).first,
      );
      expect(waiting, 0);
      expect(remote.rows('meal_entries'), hasLength(1));
    });
  });

  testWidgets('fits a small screen with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await inTime(() async {
      await openRefused(tester);
      expect(tester.takeException(), isNull);
    });
  });

  test('every kind of row has a name and a reason, and nothing raw', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    closeAfter(db);
    final logs = LogRepository(db);
    await withClock(Clock.fixed(testNow), () async {
      await ProfileRepository(db).saveProfile(
        ProfileAnswers(
          goal: GoalType.maintain,
          birthDate: DateTime(1996, 5, 10),
          sex: Sex.female,
          heightCm: 155,
          weightKg: 50,
          activity: ActivityLevel.sedentary,
        ),
      );
      await logs.logEntry(_meal('Dal', 200));
      await logs.addWater(day: testNow);
      await logs.setStepsForDay(day: testNow, steps: 8000);
      await logs.saveMealTemplate(
        name: 'Thali',
        items: const [
          SavedMealDraftItem(
            name: 'Roti',
            grams: 40,
            kcal: 100,
            proteinG: 3,
            carbsG: 20,
            fatG: 1,
          ),
        ],
      );
    });
    final refused = <RefusedRow, String?>{};
    for (final table in SyncEngine.sent.keys) {
      final rows = await db
          .customSelect('SELECT id, updated_at FROM $table')
          .get();
      for (final row in rows) {
        refused[(table, row.data['id'], row.data['updated_at'])] = '22P02';
      }
    }
    final changes = RefusedChanges(db);
    final found = await changes.find(refused);
    expect(
      found.map((it) => it.name),
      unorderedEquals([
        'Your details',
        'Your targets',
        'Weigh-in, 50 kg',
        'Dal',
        'Saved meal: Thali',
        'Roti, in the saved meal Thali',
        'Water, 250 ml',
        'Steps, 8,000',
      ]),
    );
    // The plan in use can't be removed: the app needs it.
    expect([
      for (final it in found)
        if (!it.canRemove) it.name,
    ], unorderedEquals(['Your details', 'Your targets']));
    expect(found.map((it) => it.why).toSet(), ['Your account can’t read it.']);

    // A saved meal goes with its foods.
    await changes.remove(
      found.firstWhere((it) => it.name == 'Saved meal: Thali'),
    );
    expect(await logs.getSavedMeals(), isEmpty);
    expect(await changes.find(refused), hasLength(6));
  });
}
