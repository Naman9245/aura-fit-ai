import 'dart:io';

import 'package:aurafit/app.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/account_data.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/features/today/today_screen.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/meal_text_parser.dart';
import 'package:aurafit/services/speech.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

class _StubParseRemote implements MealParseRemote {
  _StubParseRemote({this.items = const []});

  @override
  bool isConfigured = true;

  List<RawAiMealItem> items;
  MealParseFallbackReason? error;

  @override
  Future<List<RawAiMealItem>> parseText(String text) async {
    if (error case final reason?) {
      throw MealParseFallbackException(reason);
    }
    return items;
  }
}

/// Speech that "hears" [said], or can't listen at all.
class _StubSpeech implements SpeechInput {
  _StubSpeech(this.said);

  String? said;

  /// How often it was asked to listen.
  int listened = 0;

  @override
  Future<SpeechResult> listen({required String prompt}) async {
    listened++;
    return switch (said) {
      final said? => SpeechResult(SpeechStatus.heard, said),
      null => const SpeechResult(SpeechStatus.unavailable),
    };
  }
}

/// Takes its time over a glass of water, as a busy phone does.
class _SlowLog extends LogRepository {
  _SlowLog(super._db);

  @override
  Future<UndoAction> addWater({required DateTime day, int ml = 250}) async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    return super.addWater(day: day, ml: ml);
  }
}

/// Takes as long to say whether they know who hears the mic.
class _SlowAccountData extends AccountData {
  _SlowAccountData(super._db);

  @override
  Future<bool> knowsWhoListens() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    return super.knowsWhoListens();
  }
}

Future<AppDatabase> _pumpToday(
  WidgetTester tester, {
  _StubParseRemote? parseRemote,
  _StubSpeech? speech,
  Future<void> Function(AppDatabase db)? extraSeed,
  bool slow = false,
  double width = 1080 / 2.625,
}) async {
  tester.view
    ..physicalSize = Size(width * 2.625, 2400)
    ..devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  addTearDown(db.close);
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));

  final seedJson = await tester.runAsync(
    () => File('assets/foods.json').readAsString(),
  );
  final foodRepo = FoodRepository(db, loadSeedJson: () async => seedJson!);

  await tester.runAsync(() async {
    await ProfileRepository(db).saveProfile(
      ProfileAnswers(
        goal: GoalType.loseFat,
        birthDate: DateTime(1998, 5, 10),
        sex: Sex.female,
        heightCm: 162,
        weightKg: 65,
        activity: ActivityLevel.lightlyActive,
        diet: DietType.veg,
      ),
    );
    if (extraSeed != null) await extraSeed(db);
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        if (slow) ...[
          logRepositoryProvider.overrideWithValue(_SlowLog(db)),
          accountDataProvider.overrideWithValue(_SlowAccountData(db)),
        ],
        foodRepositoryProvider.overrideWithValue(foodRepo),
        if (parseRemote != null)
          mealParseRemoteProvider.overrideWithValue(parseRemote),
        if (speech != null) speechInputProvider.overrideWithValue(speech),
      ],
      child: const AuraApp(startAt: Routes.today),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Finder _verticalScrollable() => find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  final verticals = _verticalScrollable();
  if (target.evaluate().isEmpty && verticals.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(target, 180, scrollable: verticals.last);
  }
  if (Scrollable.maybeOf(tester.element(target.first)) != null) {
    await Scrollable.ensureVisible(
      tester.element(target.first),
      alignment: 0.35,
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text);
  await _scrollTo(tester, target);
  await tester.tap(target.first);
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(AuraTabBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

/// The Food tab's box for typing a meal.
Finder _typeItBox() =>
    find.widgetWithText(TextField, '2 toast, 1 bowl of chilli, salad');

/// The calories left as they're painted: the number, how wide it is and the
/// room it has beside "kcal left", then how big its letters are and how big
/// they could be. Null while another page is over them.
({String words, double width, double room, double size, double fits})?
_caloriesLeft(WidgetTester tester) {
  final number = find.descendant(
    of: find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          (w.properties.label ?? '').contains('kilocalories eaten'),
    ),
    matching: find.byType(RichText),
  );
  if (number.evaluate().isEmpty) return null;
  final text = tester.renderObject<RenderParagraph>(number);
  final card = tester.renderObject<RenderBox>(find.byType(CaloriesStage));
  final scale = text.getTransformTo(card).getMaxScaleOnAxis();
  final words = text.text.toPlainText();
  final room = card.size.width - 22 * 2 - 74;
  return (
    words: words,
    width: text.size.width * scale,
    room: room,
    size: text.text.style!.fontSize! * scale,
    fits: AuraType.fit(
      words,
      AuraType.tall,
      width: room,
      max: 208 * (card.size.width + 22) / 412,
    ),
  );
}

/// Plays the calories left on to [to], past 1,000, a frame at a time. They
/// keep to their room all the way, and get to their size without a jump.
Future<void> _watchCount(WidgetTester tester, {required String to}) async {
  final frames = [?_caloriesLeft(tester)];
  for (var i = 0; i < 90; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (_caloriesLeft(tester) case final now?) frames.add(now);
  }
  final last = frames.last;
  expect(last.words, to);
  expect(
    {for (final f in frames) f.words.length},
    {'999'.length, '1,000'.length},
    reason: 'the count to $to was on show on both sides of 1,000',
  );
  for (final f in frames) {
    expect(
      f.width,
      // Give or take how a system rounds its letters.
      lessThan(f.room + 0.1),
      reason: '${f.words} on the way to $to',
    );
  }
  // At rest they're as big as they fit.
  expect(last.size, closeTo(last.fits, 0.01));
  final way = (last.size - frames.first.size).abs();
  for (var i = 1; i < frames.length; i++) {
    expect(
      (frames[i].size - frames[i - 1].size).abs(),
      lessThan(way / 3),
      reason: 'from ${frames[i - 1].words} to ${frames[i].words}',
    );
  }
}

void main() {
  for (final width in [360.0, 411.0]) {
    testWidgets('the portion pill hugs the roti amount at $width', (
      tester,
    ) async {
      await withClock(Clock.fixed(testNow), () async {
        final remote = _StubParseRemote(
          items: const [
            RawAiMealItem(
              name: 'Plain Roti',
              searchQuery: 'phulka',
              quantity: 2,
              unit: 'roti',
              oilLevel: OilLevel.low,
              estimatedGrams: 80,
              kcal: 194,
              proteinG: 6.9,
              carbsG: 40.5,
              fatG: 1.0,
              confidence: ParseConfidence.high,
            ),
          ],
        );
        await _pumpToday(tester, width: width, parseRemote: remote);
        await _openTab(tester, 'Food');
        await tester.enterText(_typeItBox(), '2 roti');
        await _tap(tester, 'Read it');
        final words = find.text('2 medium rotis');
        await _scrollTo(tester, words);
        final pill = find.ancestor(of: words, matching: find.byType(StepKeys));
        final text = tester.renderObject<RenderParagraph>(words);
        expect(
          tester.getSize(pill).width,
          lessThanOrEqualTo(
            text.getMaxIntrinsicWidth(double.infinity) + 2 * 48 + 1,
          ),
        );
      });
    });
  }

  testWidgets('a quick second tap, or back, while a sheet saves closes only '
      'that sheet', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await _pumpToday(tester, slow: true);
      Future<void> openWater() async {
        await _scrollTo(tester, find.text('250 ml'));
        await tester.tap(find.bySemanticsLabel(RegExp('^Water, ')).first);
        await tester.pumpAndSettle();
        expect(find.text('Log water'), findsOneWidget);
      }

      void expectWater(String litres) {
        expect(tester.takeException(), isNull);
        expect(find.text('Log water'), findsNothing);
        expect(find.byType(AuraTabBar), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('^Water, $litres L of')),
          findsOneWidget,
        );
      }

      final glass = find.bySemanticsLabel('Add 250 ml, Glass');
      await openWater();
      final at = tester.getCenter(glass);
      await tester.tapAt(at);
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expectWater('0.25');

      await openWater();
      await tester.tapAt(tester.getCenter(glass));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectWater('0.5');
    });
  });

  testWidgets(
    'Today searches foods offline, switches oil level, edits/deletes entries, and undoes 250 ml water',
    (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        final db = await _pumpToday(tester);

        // Ideas for the next meal, breakfast at 9 (PRD C5).
        await _scrollTo(tester, find.text('Next meal'));
        expect(find.text('Next meal'), findsOneWidget);

        // 1-tap +250 ml water and 1-tap Undo (PRD N5, N11).
        await _scrollTo(tester, find.text('250 ml'));
        await tester.tap(find.text('250 ml'));
        // The litres count up to the new amount.
        await tester.pumpAndSettle();
        expect(
          find.bySemanticsLabel(RegExp('^Water, 0.25 L of')),
          findsOneWidget,
        );
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel(RegExp('^Water, 0 L of')), findsOneWidget);

        // Search & log Phulka with Home style ghee (PRD N1, N9), from the
        // button at the top.
        await tester.drag(_verticalScrollable().last, const Offset(0, 3000));
        await tester.pumpAndSettle();
        await _tap(tester, 'Log food');
        await tester.enterText(
          find.widgetWithText(TextField, 'Search foods'),
          'phulka',
        );
        await tester.pumpAndSettle();
        await _tap(tester, 'Phulka / Plain Roti');

        // Shows explicit recipe assumption and oil choices.
        expect(find.textContaining('Assumes:'), findsOneWidget);
        await _tap(tester, '2');
        await _tap(tester, 'Home style');
        await _tap(tester, 'Add to breakfast');
        // The logger stays open for the rest of the meal.
        expect(find.text('1 added to breakfast'), findsOneWidget);
        await _tap(tester, 'Done');

        // On the Food tab: the entry shows its portion and oil choice.
        await _openTab(tester, 'Food');
        await _scrollTo(
          tester,
          find.textContaining('2 medium rotis · Home style'),
        );
        expect(
          find.textContaining('2 medium rotis · Home style'),
          findsOneWidget,
        );

        // Tap logged entry to remove it, then verify soft-delete (PRD N11).
        await tester.tap(find.textContaining('2 medium rotis · Home style'));
        await tester.pumpAndSettle();
        await _tap(tester, 'Remove entry');
        expect(
          find.textContaining('2 medium rotis · Home style'),
          findsNothing,
        );

        // Log a few samosas on the scrollable wheel, without the keyboard.
        await tester.tap(find.textContaining(RegExp(r'^Search \d+ foods$')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Search foods'),
          'samosa',
        );
        await tester.pumpAndSettle();
        await _tap(tester, 'Samosa (Aloo)');
        const one = '1 medium samosa  (80 g)';
        expect(find.text(one), findsOneWidget);

        // Spin the wheel left for more of them.
        await tester.drag(
          find.byType(ListWheelScrollView),
          const Offset(-450, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text(one), findsNothing);
        await _tap(tester, 'Add to breakfast');

        final allRows = await tester.runAsync(
          () => db.select(db.mealEntries).get(),
        );
        expect(allRows, hasLength(2));
        expect(allRows!.first.deletedAt, isNotNull);
        expect(allRows.last.portionUnit, 'medium samosa');
        expect(allRows.last.portionCount, greaterThan(1));
      });
    },
  );

  testWidgets(
    'repeats yesterday’s breakfast in 1 tap and shows 7-day average on an over-target day',
    (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        final yesterday = DateTime(
          testNow.year,
          testNow.month,
          testNow.day - 1,
        );
        await _pumpToday(
          tester,
          extraSeed: (db) => LogRepository(db).logEntry(
            NewMealEntry(
              name: 'Poha',
              meal: Meal.breakfast,
              day: yesterday,
              portionUnit: 'katori',
              portionCount: 1,
              oilLevel: OilLevel.home,
              grams: 150,
              kcal: 240,
              proteinG: 5,
              carbsG: 42,
              fatG: 6,
              source: EntrySource.search,
            ),
          ),
        );

        // Repeat yesterday's breakfast in 1 tap (PRD N3).
        await _openTab(tester, 'Food');
        await _scrollTo(
          tester,
          find.textContaining('Repeat yesterday (1 item · 240 kcal)'),
        );
        expect(
          find.textContaining('Repeat yesterday (1 item · 240 kcal)'),
          findsOneWidget,
        );
        await _tap(tester, 'Repeat yesterday (1 item · 240 kcal)');
        expect(find.text('Poha'), findsWidgets);

        // Log a big wedding feast via Quick add offline (PRD N12, D2, D4).
        await _tap(tester, 'Quick add');
        await tester.enterText(
          find.widgetWithText(TextField, 'Dish name (optional)'),
          'Wedding thali feast',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Calories'),
          '2100',
        );
        await tester.enterText(find.widgetWithText(TextField, 'Protein'), '55');
        await _tap(tester, 'Add to breakfast');

        // Today has the calm amber feedback and the 7-day average.
        await _openTab(tester, 'Today');
        expect(find.textContaining('kcal\nover'), findsOneWidget);
        expect(
          find.textContaining('One day doesn’t change the week'),
          findsOneWidget,
        );
        await _scrollTo(tester, find.textContaining('2 days logged'));
        expect(find.textContaining('2 days logged'), findsOneWidget);
      });
    },
  );

  testWidgets(
    'a meal typed on Food is read by AI, checked before saving, and falls back cleanly offline',
    (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        final remote = _StubParseRemote(
          items: const [
            RawAiMealItem(
              name: 'Plain Roti',
              searchQuery: 'phulka',
              quantity: 2,
              unit: 'piece',
              oilLevel: OilLevel.low,
              estimatedGrams: 80,
              kcal: 194,
              proteinG: 6.9,
              carbsG: 40.5,
              fatG: 1.0,
              confidence: ParseConfidence.high,
            ),
            RawAiMealItem(
              name: 'Hostel special curry',
              searchQuery: 'mystery hostel special',
              quantity: 1,
              unit: 'katori',
              oilLevel: OilLevel.home,
              estimatedGrams: 150,
              kcal: 210,
              proteinG: 7,
              carbsG: 18,
              fatG: 12,
              confidence: ParseConfidence.low,
            ),
          ],
        );

        await _pumpToday(tester, parseRemote: remote);
        // Typed on the Food tab, read as soon as the logger opens.
        await _openTab(tester, 'Food');
        await tester.enterText(
          _typeItBox(),
          '2 roti and 1 katori hostel special curry',
        );
        await _tap(tester, 'Read it');

        expect(find.text('Check your breakfast'), findsOneWidget);
        expect(find.textContaining('Verified food match'), findsOneWidget);
        await _scrollTo(
          tester,
          find.textContaining('AI estimate, tap to adjust'),
        );
        expect(
          find.textContaining('AI estimate, tap to adjust'),
          findsOneWidget,
        );
        expect(find.textContaining('Not sure about this one'), findsOneWidget);

        await _tap(tester, 'Save 2 items (404 kcal)');
        await _scrollTo(tester, find.text('Hostel special curry'));
        expect(find.text('Hostel special curry'), findsWidgets);
        // Saved, so the box is empty for the next meal.
        await tester.scrollUntilVisible(
          _typeItBox(),
          -300,
          scrollable: _verticalScrollable().last,
        );
        expect(_typeItBox(), findsOneWidget);

        // Now go offline: AI logging falls back smoothly to Search / Quick add.
        remote.error = MealParseFallbackReason.offline;
        await _scrollTo(tester, _typeItBox());
        await tester.enterText(_typeItBox(), '1 katori dal');
        await _tap(tester, 'Read it');

        expect(find.text('You’re offline right now.'), findsOneWidget);
        await _tap(tester, 'Quick add');
        expect(
          find.widgetWithText(TextField, 'Dish name (optional)'),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    'a thali in one go: + adds as last time, the tray shows it, Done undoes it all',
    (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        final yesterday = DateTime(
          testNow.year,
          testNow.month,
          testNow.day - 1,
        );
        final db = await _pumpToday(
          tester,
          // Yesterday's lunch: 3 small rotis, low oil.
          extraSeed: (db) => LogRepository(db).logEntry(
            NewMealEntry(
              foodId: '019a9000-0000-7000-8000-000000000079',
              name: 'Phulka / Plain Roti',
              meal: Meal.lunch,
              day: yesterday,
              portionUnit: 'small roti',
              portionCount: 3,
              oilLevel: OilLevel.low,
              grams: 90,
              kcal: 280,
              proteinG: 9,
              carbsG: 56,
              fatG: 2,
              source: EntrySource.search,
            ),
          ),
        );

        await _openTab(tester, 'Food');
        await _tap(tester, 'Lunch');
        await tester.tap(find.textContaining(RegExp(r'^Search \d+ foods$')));
        await tester.pumpAndSettle();
        // Before typing: what's usual at lunch, then the thali rows.
        expect(find.text('Often at lunch'), findsOneWidget);
        expect(find.text('Build a plate'), findsOneWidget);
        // Phulka starts where it was last time.
        expect(find.textContaining('3 small rotis'), findsWidgets);

        // + adds it as last time, and the logger stays open.
        await tester.tap(find.byTooltip('Add Phulka / Plain Roti').first);
        await tester.pumpAndSettle();
        expect(find.text('1 added to lunch'), findsOneWidget);
        expect(find.text('Added'), findsWidgets);

        // A dal from the thali row.
        await _tap(tester, 'Lentils & beans');
        await tester.tap(find.byTooltip('Add Toor Dal Tadka (Home Style)'));
        await tester.pumpAndSettle();
        // A vegetarian's protein row: the paneer card, and no chicken.
        await _tap(tester, 'Protein');
        expect(find.text('Paneer'), findsOneWidget);
        expect(find.text('Chicken'), findsNothing);
        expect(find.text('Home-Style Chicken Curry'), findsNothing);

        // Searching still works, with + on every result.
        await tester.enterText(
          find.widgetWithText(TextField, 'Search foods'),
          'plain curd',
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byTooltip('Add Plain Curd / Dahi (Home Set)').first,
        );
        await tester.pumpAndSettle();
        expect(find.text('3 added to lunch'), findsOneWidget);

        // The tray: take the curd back off.
        await tester.tap(find.text('3 added to lunch'));
        await tester.pumpAndSettle();
        expect(find.text('Added to lunch'), findsOneWidget);
        await tester.tap(find.byTooltip('Remove Plain Curd / Dahi (Home Set)'));
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('Remove Plain Curd / Dahi (Home Set)'),
          findsNothing,
        );
        expect(find.text('2 added to lunch'), findsOneWidget);
        await tester.tap(find.text('Done').last);
        await tester.pumpAndSettle();

        // Back on Food: both saved, with one Undo for the lot.
        final live = await tester.runAsync(
          () => (db.select(
            db.mealEntries,
          )..where((e) => e.deletedAt.isNull())).get(),
        );
        final today = live!.where((e) => e.day == diaryDay(testNow)).toList();
        expect(today.map((e) => e.name), [
          'Phulka / Plain Roti',
          'Toor Dal Tadka (Home Style)',
        ]);
        expect(today.first.portionUnit, 'small roti');
        expect(today.first.portionCount, 3);
        expect(today.first.oilLevel, OilLevel.low);
        expect(find.text('Logged 2 items to lunch'), findsOneWidget);
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        final after = await tester.runAsync(
          () => (db.select(
            db.mealEntries,
          )..where((e) => e.deletedAt.isNull())).get(),
        );
        expect(after!.where((e) => e.day == diaryDay(testNow)), isEmpty);
      });
    },
  );

  testWidgets('speaking a meal fills the box and reads it', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      final speech = _StubSpeech('2 roti and 1 katori hostel special curry');
      final remote = _StubParseRemote(
        items: const [
          RawAiMealItem(
            name: 'Plain Roti',
            searchQuery: 'phulka',
            quantity: 2,
            unit: 'roti',
            oilLevel: OilLevel.low,
            estimatedGrams: 80,
            kcal: 194,
            proteinG: 6.9,
            carbsG: 40.5,
            fatG: 1.0,
            confidence: ParseConfidence.high,
          ),
        ],
      );
      await _pumpToday(tester, parseRemote: remote, speech: speech);
      await _openTab(tester, 'Food');
      await tester.tap(find.byTooltip('Speak your meal'));
      await tester.pumpAndSettle();
      await _tap(tester, 'OK, listen');
      // Heard, then read straight away.
      expect(find.text('Check your breakfast'), findsOneWidget);
      expect(
        find.text('2 roti and 1 katori hostel special curry'),
        findsOneWidget,
      );
      expect(find.textContaining('2 medium rotis'), findsWidgets);

      // A phone that can't listen says to use the keyboard's mic.
      speech.said = null;
      await tester.tap(find.byTooltip('Speak your meal'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Use the mic on your keyboard'),
        findsOneWidget,
      );
    });
  });

  testWidgets('the mic says who listens before anything does, until they say '
      'OK', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      final speech = _StubSpeech('2 roti');
      await _pumpToday(
        tester,
        parseRemote: _StubParseRemote(),
        speech: speech,
        slow: true,
      );
      await _openTab(tester, 'Food');
      final mic = find.byTooltip('Speak your meal');
      final note = find.text('Your phone listens, not AURA');

      // Two quick taps are one question, and nothing listens behind it.
      await tester.tap(mic);
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(mic);
      await tester.pumpAndSettle();
      expect(note, findsOneWidget);
      expect(speech.listened, 0);

      // A no, or a tap beside it, is no: the next tap asks again.
      await _tap(tester, 'Not now');
      await tester.tap(mic);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 8));
      await tester.pumpAndSettle();
      expect(note, findsNothing);
      expect(speech.listened, 0);
      expect(_typeItBox(), findsOneWidget);
      expect(find.text('2 roti'), findsNothing);

      await tester.tap(mic);
      await tester.pumpAndSettle();
      await _tap(tester, 'OK, listen');
      expect(speech.listened, 1);
      expect(find.text('2 roti'), findsOneWidget);

      // From then on it just listens, on the logging page too.
      await tester.tap(mic.last);
      await tester.pumpAndSettle();
      expect(note, findsNothing);
      expect(speech.listened, 2);
    });
  });

  for (final width in [412.0, 320.0]) {
    testWidgets('the calories left keep to their room while they count past '
        '1,000, on a ${width.round()} wide screen', (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        await _pumpToday(
          tester,
          width: width,
          extraSeed: (db) async {
            final goal = await ProfileRepository(db).activeGoal();
            final today = diaryDay(testNow);
            final yesterday = DateTime(today.year, today.month, today.day - 1);
            for (final (day, left) in [(today, 1093), (yesterday, 850)]) {
              await LogRepository(db).logEntry(
                NewMealEntry(
                  name: 'Poha',
                  meal: Meal.breakfast,
                  day: day,
                  portionUnit: 'katori',
                  portionCount: 1,
                  grams: 150,
                  kcal: (goal!.caloriesKcal - left).toDouble(),
                  proteinG: 5,
                  carbsG: 42,
                  fatG: 6,
                  source: EntrySource.search,
                ),
              );
            }
          },
        );
        expect(_caloriesLeft(tester)?.words, '1,093');

        // A meal takes them under it, and Undo back over it.
        await tester.tap(find.text('Log food'));
        await tester.pumpAndSettle();
        await _tap(tester, 'Quick add');
        await tester.enterText(
          find.widgetWithText(TextField, 'Calories'),
          '194',
        );
        await _scrollTo(tester, find.text('Add to breakfast'));
        await tester.tap(find.text('Add to breakfast'));
        await _watchCount(tester, to: '899');
        await tester.tap(find.text('Undo'));
        await _watchCount(tester, to: '1,093');

        // So does the other day, and coming back.
        Finder day(String name) => find.descendant(
          of: find.byType(DaySwitch),
          matching: find.text(name),
        );
        await tester.tap(day('Yesterday'));
        await _watchCount(tester, to: '850');
        await tester.tap(day('Today'));
        await _watchCount(tester, to: '1,093');
      });
    });
  }
}
