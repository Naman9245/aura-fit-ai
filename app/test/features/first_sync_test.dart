import 'dart:async';

import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_engine.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/main.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/account_plan.dart';
import '../helpers/app_harness.dart';
import '../helpers/fake_account_service.dart';
import '../helpers/fake_sync_remote.dart';

// Signing in on a phone with no plan: it only asks the questions once the
// account is known to have none.

const _asha = Account(id: 'email-1', email: 'asha@example.com');
const _looking = 'Looking for your plan';

void main() {
  late FakeAccountService accounts;
  late FakeSyncRemote remote;
  final lastMonth = testNow.subtract(const Duration(days: 30));

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    accounts = FakeAccountService()
      ..addAccount(_asha.email!, 'a-password', id: _asha.id);
    remote = FakeSyncRemote();
  });

  /// On and on, a second at a time, as the page's own timers need.
  Future<void> wait(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  Future<AppDatabase> signIn(WidgetTester tester) async {
    final db = await pumpAura(
      tester,
      startAt: Routes.signIn,
      startExtra: const SignInArgs(reason: SignInReason.returning),
      accounts: accounts,
      remote: remote,
      still: true,
    );
    await tester.tap(find.byType(Checkbox));
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      _asha.email!,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'a-password',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Sign in'));
    await tester.pump();
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    return db;
  }

  Future<List<GoalRow>> goals(WidgetTester tester, AppDatabase db) async =>
      (await tester.runAsync(() => db.select(db.goals).get()))!;

  testWidgets('a very slow connection waits for the plan, and opens it', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      putAccountPlan(remote, made: lastMonth);
      remote.held = Completer();
      final db = await signIn(tester);
      await wait(tester, 30);
      expect(find.text(_looking), findsOneWidget);
      expect(find.text('Let’s go'), findsNothing);

      remote.held!.complete();
      remote.held = null;
      await wait(tester, 2);
      await tester.pumpAndSettle();
      expect(find.text('TODAY'), findsOneWidget);
      expect((await goals(tester, db)).single.id, accountGoalId);
      expect(remote.sent, isEmpty);
    });
  });

  testWidgets('with the connection gone, it says so and tries by itself', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      putAccountPlan(remote, made: lastMonth);
      remote.offline = true;
      await signIn(tester);
      await wait(tester, 25);
      expect(find.text(_looking), findsOneWidget);
      expect(find.textContaining('You’re offline'), findsOneWidget);

      remote.offline = false;
      await wait(tester, 25);
      await tester.pumpAndSettle();
      expect(find.text('TODAY'), findsOneWidget);
    });
  });

  testWidgets('Try again doesn’t wait for that', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      putAccountPlan(remote, made: lastMonth);
      remote.offline = true;
      await signIn(tester);
      await wait(tester, 2);
      remote.offline = false;
      await tester.tap(find.text('Try again'));
      await wait(tester, 2);
      await tester.pumpAndSettle();
      expect(find.text('TODAY'), findsOneWidget);
    });
  });

  testWidgets('it opens with the rest of the diary still on its way', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      putAccountPlan(remote, made: lastMonth);
      remote
        ..held = Completer()
        ..heldTable = 'meal_entries';
      await signIn(tester);
      await wait(tester, 5);
      await tester.pumpAndSettle();
      expect(find.text('TODAY'), findsOneWidget);
      remote.held!.complete();
      await wait(tester, 2);
    });
  });

  testWidgets('a plan that comes while signing out doesn’t open', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      putAccountPlan(remote, made: lastMonth);
      remote.held = Completer();
      final db = await signIn(tester);
      await wait(tester, 5);
      await tester.tap(find.text('Sign out'));
      await tester.pump();
      expect(find.text('Signing out…'), findsOneWidget);
      remote.held!.complete();
      remote.held = null;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('TODAY'), findsNothing);
      }
      await tester.pumpAndSettle();
      expect(find.text('Let’s go'), findsOneWidget);
      expect(await goals(tester, db), isEmpty);
    });
  });

  testWidgets('a session that ends meanwhile says so', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      remote.offline = true;
      await signIn(tester);
      await wait(tester, 2);
      accounts.expire();
      await wait(tester, 2);
      expect(find.textContaining('Your session ended'), findsOneWidget);
      await tester.tap(find.text('Sign out'));
      await wait(tester, 2);
      await tester.pumpAndSettle();
      expect(find.text('Let’s go'), findsOneWidget);
    });
  });

  testWidgets('an account known to have no plan gets the questions', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      remote.held = Completer();
      await signIn(tester);
      await wait(tester, 30);
      expect(find.text(_looking), findsOneWidget);
      remote.held!.complete();
      remote.held = null;
      await wait(tester, 2);
      await tester.pumpAndSettle();
      expect(find.text('Let’s go'), findsOneWidget);
    });
  });

  testWidgets('signing out is always there', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      remote.offline = true;
      final db = await signIn(tester);
      await wait(tester, 2);
      await tester.ensureVisible(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
      await wait(tester, 2);
      await tester.pumpAndSettle();
      expect(find.text('Let’s go'), findsOneWidget);
      expect(accounts.current, isNull);
      final owner = await tester.runAsync(
        () => db.select(db.syncAccount).get(),
      );
      expect(owner, isEmpty);
    });
  });

  group('the app closed while it waited', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      SharedPreferences.setMockInitialValues({'story.seen': true});
      await belongsTo(db, _asha);
    });
    tearDown(() => db.close());

    Future<void> sync() => SyncEngine(db, remote).sync(_asha.id);

    Future<String> start() async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          accountServiceProvider.overrideWithValue(
            FakeAccountService(signedIn: _asha),
          ),
        ],
      );
      addTearDown(container.dispose);
      return (await startingPoint(container)).$1;
    }

    test('goes on waiting before anything arrived', () async {
      expect(await start(), '/your-plan');
    });

    test('even when Josh hasn’t said hello on this phone', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await start(), '/your-plan');
    });

    test('asks once the account answered that there’s none', () async {
      await sync();
      expect(await start(), Routes.onboarding);
    });

    test('goes on waiting with the profile here but not its targets', () async {
      putAccountPlan(remote, made: lastMonth);
      remote
        ..held = Completer()
        ..heldTable = 'goals';
      final running = sync();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(await ProfileRepository(db).hasProfile(), isTrue);
      expect(await start(), '/your-plan');

      remote.held!.complete();
      await running;
      expect(await start(), Routes.today);
    });
  });
}
