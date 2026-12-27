import 'dart:async';

import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/account_data.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/data/sync/sync_engine.dart';
import 'package:aurafit/features/account/account_sheet.dart';
import 'package:aurafit/models/options.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_account_service.dart';
import '../helpers/fake_sync_remote.dart';

void main() {
  const me = Account(id: 'account-1', email: 'me@example.com');
  late AppDatabase db;
  late FakeSyncRemote remote;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    remote = FakeSyncRemote();
  });
  tearDown(() => db.close());

  Future<void> onboard() => ProfileRepository(db).saveProfile(
    ProfileAnswers(
      goal: GoalType.gainMuscle,
      birthDate: DateTime(2004, 8, 1),
      sex: Sex.male,
      heightCm: 175,
      weightKg: 64,
      activity: ActivityLevel.active,
    ),
  );

  /// Real timers, shortened: settle after 20 ms, retry after 100 ms, so a
  /// test second stands for the app's minutes.
  ProviderContainer start({Account? signedIn, FoodRepository? foods}) {
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        if (foods != null) foodRepositoryProvider.overrideWithValue(foods),
        accountServiceProvider.overrideWithValue(
          FakeAccountService(signedIn: signedIn),
        ),
        syncRemoteProvider.overrideWithValue(remote),
        syncSettleProvider.overrideWithValue(const Duration(milliseconds: 20)),
        syncRetryProvider.overrideWithValue(const Duration(milliseconds: 100)),
      ],
    );
    addTearDown(container.dispose);
    // The app listens for as long as it runs, as AuraApp does.
    container.listen(syncControllerProvider, (_, _) {});
    return container;
  }

  /// Waits until sync is [phase].
  Future<SyncStatus> until(ProviderContainer container, SyncPhase phase) {
    final reached = Completer<SyncStatus>();
    final listening = container.listen(syncControllerProvider, (_, status) {
      if (status.phase == phase && !reached.isCompleted) {
        reached.complete(status);
      }
    }, fireImmediately: true);
    return reached.future
        .timeout(const Duration(seconds: 5))
        .whenComplete(listening.close);
  }

  test('signed out: off, and nothing leaves the phone', () async {
    await onboard();
    final container = start();
    container.read(syncControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(container.read(syncControllerProvider).phase, SyncPhase.off);
    expect(remote.sent, isEmpty);
  });

  test(
    'signed in before agreeing: nothing leaves the phone, whoever asks',
    () async {
      await onboard();
      final container = start(signedIn: me);
      // By itself as the app opens, after a change, and by hand.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await ProfileRepository(db).saveRoutine(null);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final asked = await container
          .read(syncControllerProvider.notifier)
          .syncNow(as: me);

      expect(asked.phase, SyncPhase.off);
      expect(remote.sent, isEmpty);
      expect(await AccountData(db).owner(), isNull);
    },
  );

  test('agreeing while a sync by itself is under way still counts', () async {
    await onboard();
    final container = start(signedIn: me);
    final controller = container.read(syncControllerProvider.notifier);
    final alone = controller.syncNow(as: me);
    final agreed = controller.syncNow(as: me, agreed: true);

    expect((await alone).phase, SyncPhase.off);
    expect((await agreed).phase, SyncPhase.synced);
    expect(remote.rows('profiles'), hasLength(1));
    // From then on it syncs by itself.
    expect((await controller.syncNow()).phase, SyncPhase.synced);
  });

  test('signed in, it syncs at once, then soon after each change', () async {
    await onboard();
    await belongsTo(db, me);
    final container = start(signedIn: me);
    final synced = await until(container, SyncPhase.synced);
    expect(synced.lastSynced, isNotNull);
    expect(remote.rows('goals'), hasLength(1));

    await ProfileRepository(db).saveProfile(
      ProfileAnswers(
        goal: GoalType.maintain,
        birthDate: DateTime(2004, 8, 1),
        sex: Sex.male,
        heightCm: 175,
        weightKg: 64,
        activity: ActivityLevel.active,
      ),
    );
    await until(container, SyncPhase.syncing);
    await until(container, SyncPhase.synced);
    expect(remote.rows('goals'), hasLength(2));
  });

  // The app never seeds the catalogue into SQLite: search reads the bundled
  // file. So a phone has no 'foods' sync cursor, and a dish added or
  // corrected on the server must still reach it.
  test('a food added on the server reaches a phone with no catalogue '
      'cursor', () async {
    await onboard();
    await belongsTo(db, me);
    // An empty bundle, so the server's first catalogue row is new to it.
    final foods = FoodRepository(db, loadSeedJson: () async => '[]');
    remote.put('foods', {
      'id': '019a9000-0000-7000-8000-000000009999',
      'name': 'Kathal Sabzi',
      'aliases': ['jackfruit curry'],
      'kcal_per_100g': 110,
      'protein_g_per_100g': 2.5,
      'carbs_g_per_100g': 14,
      'fat_g_per_100g': 5,
      'portions': [
        {'unit': 'katori', 'grams': 150},
      ],
      'assumption': 'Home style, 1 tsp oil a katori',
      'source': 'recipe',
      'updated_at': '2026-11-26T09:00:00Z',
      'deleted_at': null,
    });

    final container = start(signedIn: me, foods: foods);
    await until(container, SyncPhase.synced);

    final found = await foods.search('kathal');
    expect(found.map((f) => f.name), ['Kathal Sabzi']);
  });

  test('a log made offline goes up on the next retry once the network is '
      'back, with no change or reopening needed', () async {
    remote.offline = true;
    await onboard();
    await belongsTo(db, me);
    final container = start(signedIn: me);
    await until(container, SyncPhase.offline);

    // The network comes back. Nothing else happens on the phone.
    final back = DateTime.now();
    remote.offline = false;
    await until(container, SyncPhase.synced);

    // Within one retry period (20 s in the app; 100 ms here), plus the time
    // the sync takes.
    expect(
      DateTime.now().difference(back),
      lessThan(const Duration(milliseconds: 600)),
    );
    expect(remote.rows('profiles'), hasLength(1));
    expect(remote.rows('goals'), hasLength(1));
    expect(remote.rows('weight_logs'), hasLength(1));
    expect(await SyncEngine.watchWaiting(db).first, 0);
  });

  test('nothing waiting, no retries while offline', () async {
    remote.offline = true;
    await belongsTo(db, me);
    final container = start(signedIn: me);
    await until(container, SyncPhase.offline);
    final pushes = remote.pushes;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(remote.pushes, pushes);
    expect(container.read(syncControllerProvider).phase, SyncPhase.offline);
  });

  test('a sync asked for during one runs once more after it', () async {
    await onboard();
    await belongsTo(db, me);
    final container = start(signedIn: me);
    final controller = container.read(syncControllerProvider.notifier);
    // Right after signing in, the new account is named.
    final first = controller.syncNow(as: me);
    final second = controller.syncNow(as: me);
    expect((await first).phase, SyncPhase.synced);
    expect((await second).phase, SyncPhase.synced);
  });

  group('an account asked to be deleted, with the answer lost', () {
    late FakeAccountService accounts;

    ProviderContainer open() {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          accountServiceProvider.overrideWithValue(accounts),
          syncRemoteProvider.overrideWithValue(remote),
          syncSettleProvider.overrideWithValue(
            const Duration(milliseconds: 20),
          ),
          syncRetryProvider.overrideWithValue(const Duration(milliseconds: 60)),
        ],
      );
      addTearDown(container.dispose);
      container.listen(syncControllerProvider, (_, _) {});
      return container;
    }

    setUp(() async {
      accounts = FakeAccountService(signedIn: me)..loseAnswers = true;
      await onboard();
      await belongsTo(db, me);
      await AccountData(db).askingToDelete();
    });

    test('gets nothing while nobody knows, and is asked about again', () async {
      final container = open();
      await until(container, SyncPhase.deletionUnknown);
      // Something logged meanwhile doesn't go up either.
      await ProfileRepository(db).saveRoutine(null);
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(remote.sent, isEmpty);
      expect(accounts.looks, greaterThan(2));
      expect(
        container.read(syncControllerProvider).phase,
        SyncPhase.deletionUnknown,
      );
    });

    test('still gets nothing after the app was closed', () async {
      final first = open();
      await until(first, SyncPhase.deletionUnknown);
      first.dispose();

      await until(open(), SyncPhase.deletionUnknown);
      expect(remote.sent, isEmpty);
    });

    test('is found gone, once, and gets nothing ever again', () async {
      await accounts.deleteAccount().catchError((Object _) {});
      final container = open();
      await until(container, SyncPhase.deletionUnknown);
      accounts.loseAnswers = false;
      await until(container, SyncPhase.deleted);

      final looks = accounts.looks;
      await container.read(syncControllerProvider.notifier).syncNow();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(accounts.looks, looks);
      expect(remote.sent, isEmpty);
    });

    test('is found there, and saving goes on', () async {
      final container = open();
      final said = <bool>[];
      container.listen(
        syncControllerProvider,
        (_, now) => said.add(now.stillThere),
      );
      await until(container, SyncPhase.deletionUnknown);
      accounts.loseAnswers = false;
      await until(container, SyncPhase.synced);

      expect(said.where((it) => it), hasLength(1));
      expect(await AccountData(db).deletionAsked(), isFalse);
      expect(remote.rows('profiles'), hasLength(1));
    });

    test('is asked about even with nothing to send', () async {
      await db.customStatement('UPDATE profiles SET dirty = 0');
      await db.customStatement('UPDATE goals SET dirty = 0');
      await db.customStatement('UPDATE weight_logs SET dirty = 0');
      final container = open();
      await until(container, SyncPhase.deletionUnknown);
      accounts.loseAnswers = false;
      await until(container, SyncPhase.synced);
    });
  });

  test("another account's data: it stops, and says so", () async {
    await onboard();
    await belongsTo(db, me);
    final first = start(signedIn: me);
    await until(first, SyncPhase.synced);
    first.dispose();

    final second = start(
      signedIn: const Account(id: 'account-2', email: 'other@example.com'),
    );
    await until(second, SyncPhase.otherAccount);
  });

  group('something changed while a sync runs', () {
    final today = DateTime(2026, 12, 25);

    /// The app, open and synced with everything but the food list, whose
    /// answer is still on its way.
    Future<ProviderContainer> almostDone() async {
      await onboard();
      await belongsTo(db, me);
      remote
        ..held = Completer()
        ..heldTable = 'foods';
      final container = start(signedIn: me);
      await pumpUntil(() => remote.rows('weight_logs').isNotEmpty);
      await pumpUntil(() async => await SyncEngine.watchWaiting(db).first == 0);
      expect(container.read(syncControllerProvider).phase, SyncPhase.syncing);
      return container;
    }

    bool weighedIn() => remote
        .rows('weight_logs')
        .values
        .any((row) => row['weight_kg'] == 71.5);

    void letGo() {
      final held = remote.held!;
      remote.held = null;
      held.complete();
    }

    test('goes up by itself once it’s over', () async {
      final container = await almostDone();
      await LogRepository(db).addWater(day: today);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(remote.rows('health_samples'), isEmpty);

      letGo();
      await pumpUntil(() => remote.rows('health_samples').isNotEmpty);
      await until(container, SyncPhase.synced);
      expect(remote.rows('health_samples'), hasLength(1));
      expect(await SyncEngine.watchWaiting(db).first, 0);
    });

    test('also when the connection went before it was over', () async {
      final container = await almostDone();
      await LogRepository(db).addWater(day: today);
      remote.offline = true;
      letGo();
      await until(container, SyncPhase.offline);
      remote.offline = false;
      await pumpUntil(() => remote.rows('health_samples').isNotEmpty);
    });

    test('whenever it is, all day long', () async {
      await onboard();
      await belongsTo(db, me);
      start(signedIn: me);
      // Each a little later in the sync than the one before.
      for (var i = 0; i < 40; i++) {
        await LogRepository(db).addWater(day: today, ml: 100 + i);
        await Future<void>.delayed(Duration(milliseconds: 15 + i));
      }
      await pumpUntil(() => remote.rows('health_samples').length == 40);
      await pumpUntil(() async => await SyncEngine.watchWaiting(db).first == 0);
    });

    test('a weigh-in, with its table already sent', () async {
      await onboard();
      await belongsTo(db, me);
      await LogRepository(db).addWater(day: today);
      var weighed = false;
      remote.whilePushing = (table) async {
        if (table != 'health_samples' || weighed) return;
        weighed = true;
        await LogRepository(db).saveWeightForDay(day: today, weightKg: 71.5);
      };
      start(signedIn: me);
      await pumpUntil(weighedIn);
    });

    test('a favourite meal, saved between its two tables', () async {
      await onboard();
      await belongsTo(db, me);
      Future<void> save(String name) =>
          LogRepository(db).saveMealTemplate(name: name, items: const [_dal]);
      await save('Lunch');
      var saved = false;
      remote.whilePushing = (table) async {
        if (table != 'saved_meals' || saved) return;
        saved = true;
        await save('Dinner');
      };
      start(signedIn: me);
      await pumpUntil(() => remote.rows('saved_meals').length == 2);
      await pumpUntil(() => remote.rows('saved_meal_items').length == 2);
      expect(await SyncEngine.watchWaiting(db).first, 0);
    });

    test('a favourite meal the server refuses keeps its food here', () async {
      final container = await almostDone();
      remote.refuse = (table, row) => table == 'saved_meals';
      await LogRepository(db)
          .saveMealTemplate(name: 'Dinner', items: const [_dal, _dal]);
      letGo();
      await pumpUntil(() => remote.sent['saved_meals'] != null);
      await until(container, SyncPhase.synced);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(remote.sent['saved_meals'], hasLength(2), reason: 'once each way');
      expect(remote.sent['saved_meal_items'], isNull);
      final waiting = await SyncEngine.watchWaiting(db).first;
      expect(waiting, 3);
      expect(
        syncLine(
          container.read(syncControllerProvider),
          waiting,
          DateTime.now(),
        ),
        '3 changes couldn’t be saved to your account. They’re only on this '
        'phone.',
      );
    });

    test('something new beside a refused one is only waiting', () {
      const status = SyncStatus(SyncPhase.synced, refused: 1);
      expect(
        syncLine(status, 2, DateTime.now()),
        '2 changes waiting to be saved',
      );
      expect(
        syncLine(status, 0, DateTime.now()),
        'Everything is saved to your account',
      );
    });

    test('nothing goes once they’re signing out', () async {
      final container = await almostDone();
      final stopped = container.read(syncControllerProvider.notifier).stop();
      await LogRepository(db).addWater(day: today);
      letGo();
      await stopped;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(remote.rows('health_samples'), isEmpty);
    });

    test('with no change, one sync is enough', () async {
      final container = await almostDone();
      letGo();
      await until(container, SyncPhase.synced);
      final pushes = remote.pushes;
      final pulls = remote.pulls;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(remote.pushes, pushes);
      expect(remote.pulls, pulls);
    });

    test('one the server refuses isn’t sent over and over', () async {
      final container = await almostDone();
      remote.refuse = (table, row) => table == 'health_samples';
      await LogRepository(db).addWater(day: today);
      letGo();
      await pumpUntil(() => remote.sent['health_samples'] != null);
      await until(container, SyncPhase.synced);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final pushes = remote.pushes;
      final pulls = remote.pulls;
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(remote.pushes, pushes);
      expect(remote.pulls, pulls);
      // It stays on the phone, and that's said.
      final waiting = await SyncEngine.watchWaiting(db).first;
      expect(waiting, 1);
      final status = container.read(syncControllerProvider);
      expect(status.phase, SyncPhase.synced);
      expect(status.refused, 1);
      expect(
        syncLine(status, waiting, DateTime.now()),
        '1 change couldn’t be saved to your account. It’s only on this phone.',
      );

      // Something else still goes, and it does too once it's put right.
      await LogRepository(db).saveWeightForDay(day: today, weightKg: 71.5);
      await pumpUntil(weighedIn);
      expect(remote.rows('health_samples'), isEmpty);
      remote.refuse = null;
      await LogRepository(db)
          .deleteHealthSample(await db.select(db.healthSamples).getSingle());
      await pumpUntil(() => remote.rows('health_samples').isNotEmpty);
      await until(container, SyncPhase.synced);
      expect(container.read(syncControllerProvider).refused, 0);
    });
  });
}

const _dal = SavedMealDraftItem(
  name: 'Moong dal',
  portionUnit: 'katori',
  portionCount: 1,
  grams: 150,
  kcal: 162,
  proteinG: 9,
  carbsG: 22,
  fatG: 4,
);

/// Waits until [done], for a few seconds at most.
Future<void> pumpUntil(FutureOr<bool> Function() done) async {
  final late = DateTime.now().add(const Duration(seconds: 4));
  while (!await done()) {
    if (DateTime.now().isAfter(late)) fail('It never happened');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}
