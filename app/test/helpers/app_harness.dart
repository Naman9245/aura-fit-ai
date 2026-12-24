import 'package:aurafit/app.dart';
import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/links.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:drift/drift.dart' show DatabaseConnection, InsertMode, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_account_service.dart';
import 'fake_sync_remote.dart';

/// The day the widget tests happen on, so ages come out the same whenever
/// they run. Tests run inside `withClock(Clock.fixed(testNow), ...)`.
final testNow = DateTime(2026, 11, 22, 9);

/// Closes [db] once the test is over, and the app with it. One that failed
/// leaves the app open and reading: closing would wait for it for over a
/// minute.
void closeAfter(AppDatabase db) => addTearDown(
  () => db.close().timeout(const Duration(seconds: 2), onTimeout: () {}),
);

/// Makes what's on this phone [account]'s, as the first sync after agreeing
/// to it does. Leaves it alone if it's someone's already.
Future<void> belongsTo(AppDatabase db, Account account) => db
    .into(db.syncAccount)
    .insert(
      SyncAccountCompanion.insert(
        accountId: account.id,
        email: Value(account.email),
        boundAt: testNow,
      ),
      mode: InsertMode.insertOrIgnore,
    );

/// Starts the app on a phone-sized screen at [startAt], with an in-memory
/// database holding what [seed] saves. With [accounts] and [remote], it
/// signs in and syncs with those fakes; without them, it's a build with no
/// server, which never syncs. Someone signed in from the start agreed to it
/// before, so the plan is their account's ([belongsTo]), unless [seedDb] says
/// whose it is. [prefs] is what the phone already remembers.
///
/// [still] is a phone set to remove animations. The opening's characters
/// never stop moving otherwise, so tests that meet it need it to settle, or
/// play it themselves with [settle] off.
///
/// [sharp] is how many pixels each point on the screen gets. With Josh and
/// Jeet drawn, a test needs few: a frame takes seconds otherwise. [size] is
/// the screen in points, when it isn't the usual phone.
///
/// Seed here rather than after start-up: writing from outside the test's
/// fake time while the app's live queries are open deadlocks drift.
Future<AppDatabase> pumpAura(
  WidgetTester tester, {
  required String startAt,
  Object? startExtra,
  Future<void> Function(ProfileRepository repo)? seed,
  Future<void> Function(AppDatabase db)? seedDb,
  FakeAccountService? accounts,
  FakeSyncRemote? remote,
  CrashReportSwitch? crashReports,
  Future<void> Function(Uri)? openLink,
  List<Override> overrides = const [],
  Map<String, Object> prefs = const {},
  bool still = false,
  bool settle = true,
  double sharp = 2.625,
  Size? size,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  if (still) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  tester.view
    ..physicalSize = (size ?? const Size(1080, 2400) / 2.625) * sharp
    ..devicePixelRatio = sharp;
  addTearDown(tester.view.reset);

  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  closeAfter(db);
  if (seed != null) await tester.runAsync(() => seed(ProfileRepository(db)));
  if (seedDb != null) await tester.runAsync(() => seedDb(db));
  if (accounts?.current case final account?) {
    await tester.runAsync(() => belongsTo(db, account));
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        if (accounts != null)
          accountServiceProvider.overrideWithValue(accounts),
        if (remote != null) syncRemoteProvider.overrideWithValue(remote),
        if (crashReports != null)
          crashReportsProvider.overrideWithValue(crashReports),
        if (openLink != null) openLinkProvider.overrideWithValue(openLink),
        ...overrides,
      ],
      child: AuraApp(startAt: startAt, startExtra: startExtra),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return db;
}
