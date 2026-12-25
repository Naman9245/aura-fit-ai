import 'dart:async';

import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/data_export.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_account_service.dart';
import '../helpers/fake_share.dart';
import '../helpers/fake_sync_remote.dart';

const _asha = Account(id: 'email-1', email: 'asha@example.com');
const _bela = Account(id: 'email-2', email: 'bela@example.com');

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

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Files made for sharing hold the whole diary, so they go when it does.
void main() {
  late FakeShare share;
  late FakeAccountService accounts;

  setUp(() {
    share = FakeShare();
    accounts = FakeAccountService();
  });

  Future<AppDatabase> pump(
    WidgetTester tester, {
    String startAt = Routes.today,
    Object? startExtra,
    Future<void> Function(AppDatabase db)? seedDb,
  }) => pumpAura(
    tester,
    startAt: startAt,
    startExtra: startExtra,
    seed: _plan,
    seedDb: seedDb,
    accounts: accounts,
    remote: FakeSyncRemote(),
    overrides: [shareServiceProvider.overrideWithValue(share)],
    still: true,
  );

  Future<void> export(WidgetTester tester) async {
    await _tap(tester, find.byTooltip('Account'));
    await _tap(tester, find.text('Export my data'));
    expect(share.files, hasLength(2));
  }

  testWidgets('signing out clears them', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      accounts.signInAs(_asha);
      await pump(tester);
      await export(tester);
      expect(share.cleared, 0);
      await _tap(tester, find.text('Sign out'));
      await _tap(tester, find.widgetWithText(TextButton, 'Sign out'));
      expect(share.files, isEmpty);
      expect(find.text('Let’s go'), findsOne);
    });
  });

  testWidgets('deleting the account clears them, and says what it can’t '
      'reach', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      accounts.signInAs(_asha);
      await pump(tester);
      await export(tester);
      await _tap(tester, find.text('Delete account'));
      expect(
        find.textContaining('Files you exported and saved somewhere stay'),
        findsOne,
      );
      await _tap(tester, find.text('Delete everything'));
      expect(share.files, isEmpty);
    });
  });

  testWidgets('taking someone else’s plan off the phone clears theirs', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      share.files = const [ExportedFile(name: 'asha.json', content: '{}')];
      accounts.addAccount(_bela.email!, 'bela-password', id: _bela.id);
      await pump(
        tester,
        startAt: Routes.signIn,
        startExtra: const SignInArgs(reason: SignInReason.otherAccount),
        seedDb: (db) => belongsTo(db, _asha),
      );
      await _tap(tester, find.byType(Checkbox));
      for (final (label, text) in [
        ('Email', _bela.email!),
        ('Password', 'bela-password'),
      ]) {
        await tester.enterText(find.widgetWithText(TextField, label), text);
      }
      await tester.pump();
      await _tap(tester, find.text('Sign in'));
      expect(share.files, hasLength(1));
      await _tap(tester, find.text('Remove it'));
      expect(share.files, isEmpty);
    });
  });

  testWidgets('signing out never waits on them, or fails with them', (
    tester,
  ) async {
    final reports = <String>[];
    debugSetErrorSink((report) => reports.add('$report'));
    addTearDown(() => debugSetErrorSink(null));
    await withClock(Clock.fixed(testNow), () async {
      accounts.signInAs(_asha);
      final db = await pump(tester);
      final answer = Completer<void>();
      share.before = () => answer.future;
      await _tap(tester, find.byTooltip('Account'));
      await _tap(tester, find.text('Sign out'));
      await _tap(tester, find.widgetWithText(TextButton, 'Sign out'));
      expect(find.text('Let’s go'), findsOne);
      answer.completeError(StateError('no'));
      await tester.pump();
      expect(reports, ['exports.clear: StateError']);
      final left = await tester.runAsync(() => db.select(db.profiles).get());
      expect(left, isEmpty);
    });
  });
}
