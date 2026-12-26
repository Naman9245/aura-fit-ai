import 'dart:async';

import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_theme.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/account_data.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/features/account/account_sheet.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/main.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/step_counter.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_account_service.dart';
import '../helpers/fake_sync_remote.dart';

// One phone, two people: nothing of one's reaches the other, and nothing
// goes up to an account until its owner has agreed.

const _asha = Account(id: 'email-1', email: 'asha@example.com');
const _bela = Account(id: 'email-2', email: 'bela@example.com');

/// A phone's step count: what was walked when, whoever was signed in.
class _Pedometer implements StepCounter {
  final walks = <(DateTime, int)>[];

  /// While set, a reading waits for it, like a slow sensor.
  Completer<void>? held;

  /// Fires when a reading has started.
  var asked = Completer<void>();
  var stops = 0;

  @override
  Future<StepStatus> status() async =>
      const StepStatus(available: true, allowed: true);

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async => stops++;

  @override
  Future<int?> stepsBetween(DateTime from, DateTime to) async {
    final steps = walks
        .where((walk) => !walk.$1.isBefore(from) && walk.$1.isBefore(to))
        .fold(0, (sum, walk) => sum + walk.$2);
    if (!asked.isCompleted) asked.complete();
    await held?.future;
    return steps;
  }
}

Future<void> _plan(ProfileRepository repo) => repo.saveProfile(
  ProfileAnswers(
    goal: GoalType.loseFat,
    birthDate: DateTime(1996, 5, 10),
    sex: Sex.female,
    heightCm: 155,
    weightKg: 50,
    activity: ActivityLevel.sedentary,
  ),
);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pump();
}

void main() {
  setUp(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  group('steps stay with whoever walked them', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late AppDatabase db;
    late _Pedometer phone;
    late DateTime now;
    final today = DateTime(2026, 11, 22);
    final yesterday = DateTime(2026, 11, 21);

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      phone = _Pedometer()
        ..walks.addAll([
          (yesterday.add(const Duration(hours: 18)), 3300),
          (today.add(const Duration(hours: 7)), 1400),
        ]);
      now = testNow;
    });
    tearDown(() => db.close());

    Future<void> aMoment() =>
        Future<void>.delayed(const Duration(milliseconds: 60));

    /// Opens the tabs: the phone's steps come in, as in AppShell.
    Future<void> openTabs() async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          stepCounterProvider.overrideWithValue(phone),
        ],
      );
      container.listen(phoneStepsProvider, (_, _) {});
      await aMoment();
      container.dispose();
    }

    Future<(int, int)> steps() async {
      final log = LogRepository(db);
      return (
        (await log.getDay(yesterday)).steps,
        (await log.getDay(today)).steps,
      );
    }

    test('a reading still under way when the plan comes off the phone is '
        'dropped', () async {
      await withClock(Clock(() => now), () async {
        await _plan(ProfileRepository(db));
        await belongsTo(db, _asha);
        phone.held = Completer();
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            stepCounterProvider.overrideWithValue(phone),
          ],
        );
        addTearDown(container.dispose);
        container.listen(phoneStepsProvider, (_, _) {});
        await phone.asked.future;

        await AccountData(db).removeAll();
        phone.held!.complete();
        await aMoment();

        expect(await db.select(db.healthSamples).get(), isEmpty);
      });
    });

    test('a reading let go only after the next person started is dropped '
        'too', () async {
      await withClock(Clock(() => now), () async {
        await _plan(ProfileRepository(db));
        await belongsTo(db, _asha);
        phone.held = Completer();
        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            stepCounterProvider.overrideWithValue(phone),
          ],
        );
        addTearDown(container.dispose);
        container.listen(phoneStepsProvider, (_, _) {});
        await phone.asked.future;

        await AccountData(db).removeAll();
        await _plan(ProfileRepository(db));
        await belongsTo(db, _bela);
        phone.held!.complete();
        await aMoment();

        expect(await steps(), (0, 0));
      });
    });

    test('the next person starts from nothing, and a walk of their own '
        'counts once', () async {
      await withClock(Clock(() => now), () async {
        await _plan(ProfileRepository(db));
        await belongsTo(db, _asha);
        await openTabs();
        expect(await steps(), (3300, 1400));

        await AccountData(db).removeAll();
        // Still Asha's walk: she takes the phone home before Bela has it.
        now = today.add(const Duration(hours: 10));
        phone.walks.add((now, 800));
        now = today.add(const Duration(hours: 11));
        await _plan(ProfileRepository(db));
        await belongsTo(db, _bela);
        await openTabs();
        expect(await steps(), (0, 0));

        phone.walks.add((today.add(const Duration(hours: 12)), 500));
        now = today.add(const Duration(hours: 13));
        await openTabs();
        await openTabs();
        expect(await steps(), (0, 500));
      });
    });

    test('signing back in keeps the day’s steps and adds to them', () async {
      await withClock(Clock(() => now), () async {
        final remote = FakeSyncRemote();
        await _plan(ProfileRepository(db));
        await belongsTo(db, _asha);
        await openTabs();
        Future<void> sync() async {
          final container = ProviderContainer(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              accountServiceProvider.overrideWithValue(
                FakeAccountService(signedIn: _asha),
              ),
              syncRemoteProvider.overrideWithValue(remote),
            ],
          );
          container.listen(syncControllerProvider, (_, _) {});
          await container
              .read(syncControllerProvider.notifier)
              .syncNow(as: _asha);
          container.dispose();
        }

        await sync();
        now = now.add(const Duration(minutes: 1));
        await AccountData(db).removeAll();
        now = now.add(const Duration(hours: 1));
        await belongsTo(db, _asha);
        await sync();
        await openTabs();
        expect(await steps(), (3300, 1400));

        now = now.add(const Duration(minutes: 30));
        phone.walks.add((now, 300));
        now = now.add(const Duration(minutes: 1));
        await openTabs();
        await openTabs();
        expect(await steps(), (3300, 1700));
      });
    });

    testWidgets('signing out stops the phone’s readings', (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        await pumpAura(
          tester,
          startAt: Routes.today,
          seed: _plan,
          seedDb: (db) => belongsTo(db, _asha),
          accounts: FakeAccountService(signedIn: _asha),
          remote: FakeSyncRemote(),
          overrides: [stepCounterProvider.overrideWithValue(phone)],
          still: true,
        );
        await tester.tap(find.byTooltip('Account'));
        await tester.pumpAndSettle();
        await _tap(tester, 'Sign out');
        await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
        await tester.pumpAndSettle();
        expect(find.text('Let’s go'), findsOneWidget);
        expect(phone.stops, 1);
      });
    });
  });

  test('whoever has the phone next is told who hears the mic again', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final data = AccountData(db);
    expect(await data.knowsWhoListens(), isFalse);

    // Said twice is the same as once.
    await data.toldWhoListens();
    await data.toldWhoListens();
    expect(await data.knowsWhoListens(), isTrue);

    await data.removeAll();
    expect(await data.knowsWhoListens(), isFalse);
  });

  testWidgets('the warning before an account is deleted can be read to its '
      'end on a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildAuraTheme(),
          home: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => deleteAccount(context, ref),
              child: const Text('Delete account'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();

    final warning = find.text(deletionText);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    final words = tester.renderObject<RenderParagraph>(
      find.descendant(of: warning, matching: find.byType(RichText)),
    );
    expect(words.size.height, words.getMaxIntrinsicHeight(words.size.width));
    expect(
      tester.getRect(warning).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('Cancel')).top),
    );
  });

  group('a phone whose plan is someone else’s', () {
    late AppDatabase db;
    late FakeAccountService accounts;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await _plan(ProfileRepository(db));
      await belongsTo(db, _asha);
    });
    tearDown(() => db.close());

    Future<(String, Object?)> startAs(
      Account? account, {
      bool seenStory = true,
    }) {
      SharedPreferences.setMockInitialValues({'story.seen': seenStory});
      accounts = FakeAccountService(signedIn: account);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          accountServiceProvider.overrideWithValue(accounts),
        ],
      );
      addTearDown(container.dispose);
      return startingPoint(container);
    }

    test('opens for its owner', () async {
      expect((await startAs(_asha)).$1, Routes.today);
    });

    test('never opens for another account', () async {
      final (location, extra) = await startAs(_bela);
      expect(location, Routes.signIn);
      expect((extra! as SignInArgs).reason, SignInReason.otherAccount);
      // Asking changes nothing: closing the app there comes back to it.
      expect((await startAs(_bela)).$1, Routes.signIn);
      expect(await db.select(db.profiles).get(), hasLength(1));
    });

    test('nor by way of the story, which shows the plan', () async {
      expect((await startAs(_bela, seenStory: false)).$1, Routes.signIn);
    });

    testWidgets('has no way past the sign-in page, and only opens emptied', (
      tester,
    ) async {
      await withClock(Clock.fixed(testNow), () async {
        final (location, extra) = (await tester.runAsync(
          () => startAs(_bela),
        ))!;
        final remote = FakeSyncRemote();
        accounts.addAccount(_bela.email!, 'bela-password', id: _bela.id);
        final app = await pumpAura(
          tester,
          startAt: location,
          startExtra: extra,
          seed: _plan,
          seedDb: (db) => belongsTo(db, _asha),
          accounts: accounts,
          remote: remote,
          still: true,
        );
        expect(find.text('Not now'), findsNothing);
        expect(find.textContaining('asha@'), findsNothing);
        expect(find.byTooltip('Account'), findsNothing);

        await tester.tap(find.byType(Checkbox));
        await _type(tester, 'Email', _bela.email!);
        await _type(tester, 'Password', 'bela-password');
        await _tap(tester, 'Sign in');
        await _tap(tester, 'Cancel');
        expect(find.byType(SignInScreen), findsOneWidget);
        expect(find.text('Not now', skipOffstage: false), findsNothing);

        await _tap(tester, 'Sign in');
        await _tap(tester, 'Remove it');

        expect(remote.sent, isEmpty);
        final left = await tester.runAsync(
          () async => (
            await app.select(app.profiles).get(),
            await app.select(app.weightLogs).get(),
            (await AccountData(app).owner())?.accountId,
          ),
        );
        expect(left!.$1, isEmpty);
        expect(left.$2, isEmpty);
        expect(left.$3, _bela.id);
      });
    });

    testWidgets('a route handed in by the phone doesn’t skip the check', (
      tester,
    ) async {
      tester.platformDispatcher.defaultRouteNameTestValue = Routes.today;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      await withClock(Clock.fixed(testNow), () async {
        await pumpAura(
          tester,
          startAt: Routes.signIn,
          seed: _plan,
          seedDb: (db) => belongsTo(db, _asha),
          accounts: FakeAccountService(signedIn: _bela),
          remote: FakeSyncRemote(),
        );
        expect(find.byType(SignInScreen), findsOneWidget);
        expect(find.byTooltip('Account'), findsNothing);
      });
    });
  });

  group('a forgotten password', () {
    late FakeAccountService accounts;
    late FakeSyncRemote remote;

    setUp(() {
      accounts = FakeAccountService()
        ..addAccount(_asha.email!, 'forgotten-password', id: _asha.id);
      remote = FakeSyncRemote();
    });

    /// Resets the password from the sign-in page, up to the new one saved.
    Future<AppDatabase> reset(
      WidgetTester tester, {
      bool tick = false,
      Future<void> Function(AppDatabase db)? seedDb,
    }) async {
      final db = await pumpAura(
        tester,
        startAt: Routes.signIn,
        startExtra: const SignInArgs(reason: SignInReason.expired),
        seed: _plan,
        seedDb: seedDb,
        accounts: accounts,
        remote: remote,
        still: true,
      );
      if (tick) await tester.tap(find.byType(Checkbox));
      await _type(tester, 'Email', _asha.email!);
      await _tap(tester, 'Forgot password?');
      await _type(tester, 'Code', FakeAccountService.code);
      await _type(tester, 'New password', 'a-new-password');
      await _tap(tester, 'Save new password');
      return db;
    }

    Future<void> comeBack(WidgetTester tester) async {
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
    }

    testWidgets('sends nothing up until they agree', (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        await reset(tester);
        await comeBack(tester);
        expect(remote.sent, isEmpty);
        expect(find.text(consentText), findsWidgets);

        await _tap(tester, 'I agree');
        await comeBack(tester);
        expect(find.byTooltip('Account'), findsOneWidget);
        expect(remote.sent.keys, {'profiles', 'goals', 'weight_logs'});
        for (final rows in remote.sent.values) {
          expect(rows, hasLength(1), reason: 'sent once');
        }
      });
    });

    testWidgets('saying no keeps the plan here and the account closed', (
      tester,
    ) async {
      await withClock(Clock.fixed(testNow), () async {
        final db = await reset(tester);
        await _tap(tester, 'Not now');
        await comeBack(tester);

        expect(remote.sent, isEmpty);
        expect(find.text('TODAY'), findsOneWidget);
        await tester.tap(find.byTooltip('Account'));
        await tester.pumpAndSettle();
        expect(find.text('Only on this phone'), findsOneWidget);
        final kept = await tester.runAsync(
          () async => (
            await db.select(db.profiles).get(),
            await AccountData(db).owner(),
          ),
        );
        expect(kept!.$1, hasLength(1));
        expect(kept.$2, isNull);
      });
    });

    testWidgets('saying no on someone else’s phone doesn’t open their plan', (
      tester,
    ) async {
      await withClock(Clock.fixed(testNow), () async {
        await reset(tester, seedDb: (db) => belongsTo(db, _bela));
        await _tap(tester, 'Not now');

        expect(remote.sent, isEmpty);
        expect(find.byType(SignInScreen), findsOneWidget);
        expect(find.text('Not now', skipOffstage: false), findsNothing);
      });
    });

    testWidgets('asks nothing more of someone who ticked the box', (
      tester,
    ) async {
      await withClock(Clock.fixed(testNow), () async {
        await reset(tester, tick: true);
        expect(find.text('I agree'), findsNothing);
        expect(find.text('TODAY'), findsOneWidget);
        expect(remote.rows('profiles'), hasLength(1));
      });
    });

    testWidgets('nor of the plan’s own account, which agreed before', (
      tester,
    ) async {
      await withClock(Clock.fixed(testNow), () async {
        await reset(tester, seedDb: (db) => belongsTo(db, _asha));
        expect(find.text('I agree'), findsNothing);
        expect(find.text('TODAY'), findsOneWidget);
        expect(remote.rows('profiles'), hasLength(1));
      });
    });

    test('left unanswered as the app closed, it starts signed out', () async {
      SharedPreferences.setMockInitialValues({'story.seen': true});
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await _plan(ProfileRepository(db));
      final left = FakeAccountService(signedIn: _asha);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          accountServiceProvider.overrideWithValue(left),
        ],
      );
      addTearDown(container.dispose);

      final (location, extra) = await startingPoint(container);
      expect(location, Routes.signIn);
      expect((extra! as SignInArgs).reason, SignInReason.savePlan);
      expect(await left.watch().first, isNull);
    });
  });
}
