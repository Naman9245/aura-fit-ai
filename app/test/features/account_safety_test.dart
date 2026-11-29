import 'dart:convert';

import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/data_restore.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

class _PickFile implements FilePicking {
  _PickFile(this.text);

  final String? text;

  @override
  Future<String?> pickText() async => text;
}

String _backup() => jsonEncode({
  'app': 'AURA FIT AI',
  'exported_at': '2026-11-20T10:00:00.000Z',
  'meal_entries': [
    for (var i = 0; i < 2; i++)
      {
        'id': '019a0000-0000-7000-8000-00000000000$i',
        'day': '2026-11-1${i + 5}',
        'meal': 'lunch',
        'name': 'Rajma chawal',
        'food_id': null,
        'portion_unit': 'plate',
        'portion_count': 1,
        'oil_level': null,
        'grams': 350,
        'kcal': 520,
        'protein_g': 18,
        'carbs_g': 90,
        'fat_g': 9,
        'source': 'search',
        'eaten_at': '2026-11-1${i + 5}T08:00:00.000Z',
      },
  ],
});

Future<void> _seed(ProfileRepository repo) async {
  await repo.saveProfile(
    ProfileAnswers(
      goal: GoalType.loseFat,
      birthDate: DateTime(1998, 1, 1),
      sex: Sex.female,
      heightCm: 160,
      weightKg: 60,
      activity: ActivityLevel.lightlyActive,
      diet: DietType.veg,
    ),
  );
}

void main() {
  testWidgets(
    'never signed in: the account sheet says what\'s only here, and restores',
    (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        final db = await pumpAura(
          tester,
          startAt: Routes.today,
          seed: _seed,
          seedDb: (db) async {
            final logs = LogRepository(db);
            for (var i = 0; i < 24; i++) {
              await logs.logEntry(
                NewMealEntry(
                  name: 'Chai',
                  meal: Meal.snack,
                  day: testNow.subtract(Duration(days: i)),
                  grams: 150,
                  kcal: 90,
                  proteinG: 3,
                  carbsG: 12,
                  fatG: 3,
                  source: EntrySource.manual,
                ),
              );
            }
          },
          overrides: [
            filePickingProvider.overrideWithValue(_PickFile(_backup())),
          ],
        );

        // 24 meals and the weigh-in from setting up: the dot is on.
        expect(
          find.byTooltip('Account: 25 logs only on this phone'),
          findsOneWidget,
        );
        await tester.tap(find.byTooltip('Account: 25 logs only on this phone'));
        await tester.pumpAndSettle();
        expect(find.text('Only on this phone'), findsOneWidget);
        expect(
          find.textContaining('25 logs are only on this phone'),
          findsOneWidget,
        );
        expect(find.text('Export my data'), findsOneWidget);

        await tester.ensureVisible(find.text('Restore from a backup'));
        await tester.tap(find.text('Restore from a backup'));
        await tester.pumpAndSettle();
        expect(find.text('Restore from a backup?'), findsOneWidget);
        await tester.tap(find.text('Pick the file'));
        await tester.pumpAndSettle();
        expect(find.text('Restored'), findsOneWidget);
        expect(find.text('Added 2 meals.'), findsOneWidget);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        final meals = await tester.runAsync(
          () => db.select(db.mealEntries).get(),
        );
        expect(meals, hasLength(26));
      });
    },
  );

  testWidgets('a file that isn\'t a backup is refused, nothing changes', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(
        tester,
        startAt: Routes.today,
        seed: _seed,
        overrides: [
          filePickingProvider.overrideWithValue(_PickFile('kcal,day\n1,2')),
        ],
      );
      // Few logs: no dot.
      expect(find.byTooltip('Account'), findsOneWidget);
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Restore from a backup'));
      await tester.tap(find.text('Restore from a backup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pick the file'));
      await tester.pumpAndSettle();
      expect(find.text('Not an AURA FIT AI backup'), findsOneWidget);
      final meals = await tester.runAsync(
        () => db.select(db.mealEntries).get(),
      );
      expect(meals, isEmpty);
    });
  });
}
