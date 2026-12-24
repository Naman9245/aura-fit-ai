import 'dart:convert';
import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/coach_rules.dart';
import 'package:aurafit/services/meal_text_parser.dart';
import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeParseRemote implements MealParseRemote {
  _FakeParseRemote({this.items = const [], this.error});

  @override
  bool isConfigured = true;

  List<RawAiMealItem> items;
  MealParseFallbackReason? error;
  int calls = 0;

  @override
  Future<List<RawAiMealItem>> parseText(String text) async {
    calls += 1;
    if (error case final reason?) {
      throw MealParseFallbackException(reason);
    }
    return items;
  }
}

void main() {
  group('evaluateDayFeedback (PRD D4)', () {
    test('over target but below maintenance shows calm amber with facts', () {
      final fb = evaluateDayFeedback(
        eatenKcal: 1720,
        targetKcal: 1600,
        maintenanceKcal: 1950,
        sex: Sex.female,
        isToday: true,
        currentHour: 20,
        mealCount: 3,
      );
      expect(fb.isAmber, isTrue);
      expect(fb.message, contains('120 kcal over target'));
      expect(fb.message, contains('still below what your body uses'));
      expect(fb.message, contains('One day doesn’t change the week'));
    });

    test('wedding day above maintenance points calmly to 7-day average', () {
      final fb = evaluateDayFeedback(
        eatenKcal: 2400,
        targetKcal: 1600,
        maintenanceKcal: 1950,
        sex: Sex.female,
        isToday: true,
        currentHour: 22,
        mealCount: 4,
      );
      expect(fb.isAmber, isTrue);
      expect(fb.message, contains('800 kcal over target'));
      expect(fb.message, contains('7-day average'));
    });

    test('never praises eating too little in the evening', () {
      final fb = evaluateDayFeedback(
        eatenKcal: 800,
        targetKcal: 1600,
        maintenanceKcal: 1950,
        sex: Sex.female,
        isToday: true,
        currentHour: 20,
        mealCount: 2,
      );
      expect(fb.isAmber, isTrue);
      expect(fb.message, contains('Is a meal missing?'));
      expect(fb.message, contains('1,200 kcal'));
    });
  });

  group('MealTextParser (PRD N2)', () {
    late AppDatabase db;
    late FoodRepository foods;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      foods = FoodRepository(
        db,
        loadSeedJson: () => File('assets/foods.json').readAsString(),
      );
    });

    tearDown(() => db.close());

    test('matches verified catalogue first and marks unknown dishes as AI estimates', () async {
      final remote = _FakeParseRemote(
        items: const [
          RawAiMealItem(
            name: 'Plain Roti',
            searchQuery: 'phulka',
            quantity: 2,
            unit: 'piece',
            oilLevel: OilLevel.low,
            estimatedGrams: 80,
            kcal: 999, // Wild AI hallucination ignored when DB matches!
            proteinG: 99,
            carbsG: 99,
            fatG: 99,
            confidence: ParseConfidence.high,
          ),
          RawAiMealItem(
            name: 'Grandma secret jackfruit halwa',
            searchQuery: 'secret jackfruit halwa',
            quantity: 1,
            unit: 'bowl',
            oilLevel: OilLevel.extra,
            estimatedGrams: 120,
            kcal: 340,
            proteinG: 3.5,
            carbsG: 48,
            fatG: 15,
            confidence: ParseConfidence.low,
          ),
        ],
      );
      final parser = MealTextParser(foods, remote);

      final drafts = await parser.parse(
        '2 phulka without ghee and grandma secret jackfruit halwa',
      );
      expect(drafts, hasLength(2));

      // First item uses verified food database macros, NOT 999 kcal!
      expect(drafts[0].isVerifiedMatch, isTrue);
      expect(drafts[0].kcal, lessThan(250));
      // "2 pieces" of roti are 2 medium rotis.
      expect(drafts[0].portionUnit, 'medium roti');
      expect(drafts[0].portionCount, 2);
      expect(drafts[0].oilLevel, OilLevel.low);

      // Second item falls back to AI estimate and never enters `foods`.
      expect(drafts[1].isVerifiedMatch, isFalse);
      expect(drafts[1].kcal, 340);
      expect(drafts[1].confidence, ParseConfidence.low);

      final all = await foods.allFoods();
      expect(
        all.where((food) => food.name.toLowerCase().contains('secret')),
        isEmpty,
        reason: 'AI estimates must never write to the shared food catalogue',
      );
      expect(all.length, greaterThanOrEqualTo(400));
    });

    test(
      'opens circuit breaker after 3 failures and resets after cooldown',
      () async {
        final remote = _FakeParseRemote(
          error: MealParseFallbackReason.aiUnavailable,
        );
        final parser = MealTextParser(foods, remote);
        final start = DateTime(2026, 11, 25, 12);

        await withClock(Clock.fixed(start), () async {
          for (var i = 0; i < 3; i++) {
            await expectLater(
              parser.parse('2 idli'),
              throwsA(isA<MealParseFallbackException>()),
            );
          }
          expect(remote.calls, 3);

          // 4th call short-circuits immediately without calling remote.
          await expectLater(
            parser.parse('2 idli'),
            throwsA(isA<MealParseFallbackException>()),
          );
          expect(remote.calls, 3);
        });

        // After 3 minutes cooldown, circuit closes and tries again.
        remote
          ..error = null
          ..items = const [];
        await withClock(
          Clock.fixed(start.add(const Duration(minutes: 3))),
          () async {
            final res = await parser.parse('2 idli');
            expect(res, isEmpty);
            expect(remote.calls, 4);
          },
        );
      },
    );

    /// What the check sheet shows for [said], when the AI thinks that one
    /// [unit] of it is [grams] and has [kcal].
    Future<ParsedMealDraft> draftOf(
      String said, {
      required String unit,
      required double grams,
      required double kcal,
      double quantity = 1,
      FoodRepository? from,
    }) async {
      final remote = _FakeParseRemote(
        items: [
          RawAiMealItem(
            name: said,
            searchQuery: said,
            quantity: quantity,
            unit: unit,
            oilLevel: OilLevel.home,
            estimatedGrams: grams * quantity,
            kcal: kcal * quantity,
            proteinG: 0,
            carbsG: 0,
            fatG: 0,
            confidence: ParseConfidence.high,
          ),
        ],
      );
      return (await MealTextParser(from ?? foods, remote).parse(said)).single;
    }

    test('moong dal is the dal, not a pancake made of it', () async {
      // Also with no other names in the list, where nothing is called just
      // "moong dal".
      final namesOnly = FoodRepository(
        db,
        loadSeedJson: () async {
          final seed = await File('assets/foods.json').readAsString();
          return jsonEncode([
            for (final food
                in (jsonDecode(seed) as List).cast<Map<String, Object?>>())
              {...food, 'aliases': <String>[]},
          ]);
        },
      );
      for (final list in [foods, namesOnly]) {
        final dal = await draftOf(
          'moong dal',
          unit: 'katori',
          grams: 150,
          kcal: 160,
          from: list,
        );
        expect(dal.name, 'Yellow Moong Dal (Home Style)');
        expect(dal.isVerifiedMatch, isTrue);
        expect((dal.portionUnit, dal.portionCount), ('katori', 1));
        expect(dal.kcal, 162);

        final chilla = await draftOf(
          'moong dal chilla',
          unit: 'piece',
          grams: 80,
          kcal: 150,
          from: list,
        );
        expect(chilla.name, 'Moong Dal Chilla');
        expect(chilla.portionUnit, 'chilla');
      }
    });

    test('a dish is never another one that has its words', () async {
      for (final (said, unit, grams, kcal, name) in [
        ('moong dal', 'bowl', 200.0, 210.0, 'Yellow Moong Dal (Home Style)'),
        ('mix dal', 'katori', 150.0, 180.0, 'Panchmel / Mix Dal'),
        ('chana dal', 'katori', 150.0, 200.0, 'Chana Dal Tadka'),
        ('masoor dal', 'katori', 150.0, 170.0, 'Masoor Dal Tadka'),
        ('lobia', 'katori', 150.0, 190.0, 'Lobia / Rongia Masala'),
        ('brown rice', 'katori', 150.0, 185.0, 'Cooked Brown Rice'),
        ('chicken gravy', 'katori', 150.0, 240.0, 'Home-Style Chicken Curry'),
        ('yogurt', 'cup', 150.0, 92.0, 'Plain Curd / Dahi (Home Set)'),
        ('boiled rajma', 'katori', 150.0, 190.0, 'Boiled Rajma (Plain)'),
      ]) {
        final draft = await draftOf(said, unit: unit, grams: grams, kcal: kcal);
        expect(draft.name, name, reason: said);
        expect(draft.isVerifiedMatch, isTrue, reason: said);
      }
    });

    test('10 pistachios are not 10 handfuls', () async {
      final draft = await draftOf(
        'pistachios',
        unit: 'piece',
        grams: 0.7,
        kcal: 4,
        quantity: 10,
      );
      expect(draft.name, 'Pistachios (Pista)');
      expect(draft.kcal, lessThan(60));
    });
  });
}
