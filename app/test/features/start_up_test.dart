import 'dart:async';
import 'dart:io';

import 'package:aurafit/app.dart';
import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/opening/opening.dart';
import 'package:aurafit/features/startup/start_up.dart';
import 'package:aurafit/main.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_share.dart';

void main() {
  late List<SafeErrorReport> reports;
  late FakeShare share;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    reports = [];
    share = FakeShare();
    debugSetErrorSink(reports.add);
    addTearDown(() => debugSetErrorSink(null));
  });

  /// Starts up as `main` does, with the test's screen for the phone's.
  Future<void> start(
    WidgetTester tester,
    Future<Widget> Function() open,
  ) async {
    final screen = ValueNotifier<Widget>(const SizedBox());
    addTearDown(screen.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: screen,
        builder: (_, app, _) => app,
      ),
    );
    unawaited(startUp(open, share: share, show: (app) => screen.value = app));
    await tester.pump();
  }

  const app = MaterialApp(home: Text('The app'));

  testWidgets('a diary that opens goes straight to the app', (tester) async {
    await start(tester, () async => app);
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('The app'), findsOne);
    expect(reports, isEmpty);
  });

  testWidgets('one that doesn’t says so, and opens on a later try', (
    tester,
  ) async {
    var tries = 0;
    Completer<void>? held;
    await start(tester, () async {
      await held?.future;
      if (++tries < 3) throw StateError('asha@example.com is not a database');
      return app;
    });
    await tester.pump();
    expect(find.text('Your diary didn’t open'), findsOne);
    expect(find.textContaining('Nothing is deleted'), findsOne);
    expect(find.textContaining('It still didn’t open'), findsNothing);

    held = Completer();
    await tester.tap(find.text('Try again'));
    await tester.pump();
    // Once at a time.
    expect(
      tester
          .widget<AuraKey>(find.widgetWithText(AuraKey, 'Opening…'))
          .onPressed,
      isNull,
    );
    held.complete();
    held = null;
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('It still didn’t open'), findsOne);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(find.text('The app'), findsOne);
    expect(tries, 3);
    // What happened, with none of what the error said.
    expect(reports.map((r) => '$r'), [
      'startup: StateError',
      'startup: StateError',
    ]);
  });

  testWidgets('a slow one says it’s still opening, then opens', (tester) async {
    final slow = Completer<Widget>();
    await start(tester, () => slow.future);
    await tester.pump(const Duration(seconds: 7));
    expect(find.text('Opening your diary'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Opening your diary'), findsOne);
    slow.complete(app);
    await tester.pump();
    await tester.pump();
    expect(find.text('The app'), findsOne);
  });

  testWidgets('a copy of the diary can be saved from there', (tester) async {
    await start(tester, () async => throw StateError('no'));
    await tester.pump();
    await tester.ensureVisible(find.text('Save a copy'));
    await tester.tap(find.text('Save a copy'));
    await tester.pumpAndSettle();
    expect(share.copies, 1);
    expect(find.textContaining('couldn’t be made'), findsNothing);

    share.before = () => throw const FileSystemException('no room');
    await tester.tap(find.text('Save a copy'));
    await tester.pumpAndSettle();
    expect(find.text('The copy couldn’t be made. Please try again.'), findsOne);
  });

  testWidgets('it fits a small phone with large text', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester, () async => throw StateError('no'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Save a copy'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Save a copy').hitTestable(), findsOne);
  });

  // The real thing: a file that can't be upgraded, put right, and tried
  // again.
  test('a diary whose upgrade failed keeps everything, and opens to the '
      'same plan once it can', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({'story.seen': true});
    final dir = await Directory.systemTemp.createTemp('aurafit_startup');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/aurafit.sqlite');
    final first = AppDatabase(NativeDatabase(file));
    await ProfileRepository(first).saveProfile(
      ProfileAnswers(
        goal: GoalType.maintain,
        birthDate: DateTime(1996, 5, 10),
        sex: Sex.female,
        heightCm: 155,
        weightKg: 50,
        activity: ActivityLevel.sedentary,
      ),
    );
    await first.customStatement('PRAGMA user_version = 8');
    await first.close();
    // Told it's from before the last upgrade, which then finds its own
    // column in the way.
    var inTheWay = true;

    Future<Widget> open() => openDiary(
      Future.value(const Opening(OpeningCut.quick)),
      newContainer: () => ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) {
            final db = AppDatabase(
              NativeDatabase(
                file,
                setup: (raw) {
                  if (inTheWay) return;
                  raw.execute(
                    'ALTER TABLE health_samples DROP COLUMN started_at',
                  );
                },
              ),
            );
            ref.onDispose(db.close);
            return db;
          }),
        ],
      ),
    );

    final shown = <Widget>[];
    await startUp(open, share: share, show: shown.add);
    expect(shown.single, isA<DiaryClosedPage>());
    expect(reports.single.where, 'startup');

    inTheWay = false;
    await (shown.single as DiaryClosedPage).onRetry();
    final scope = shown.last as UncontrolledProviderScope;
    expect((scope.child as AuraApp).startAt, Routes.today);
    final db = scope.container.read(appDatabaseProvider);
    expect((await db.select(db.profiles).get()).single.heightCm, 155);
    expect((await db.select(db.weightLogs).get()).single.weightKg, 50);
    scope.container.dispose();
    await db.close();
  });
}
