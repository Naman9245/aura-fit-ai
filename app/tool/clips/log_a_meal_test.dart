// The README's clip of logging: roti and dal for lunch, and Josh eats them.
//
//   flutter test tool/clips
import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:flutter_test/flutter_test.dart';

import '../film.dart';

void main() {
  onFilm('log_a_meal', (tester, film) async {
    await openApp(
      tester,
      at: Routes.today,
      plan: true,
      days: 9,
      seed: (db) async {
        final log = LogRepository(db);
        final day = DateTime(2026, 11, 22);
        for (final (name, kcal, protein) in const [
          ('Poha', 270.0, 6.0),
          ('Curd', 98.0, 5.0),
          ('Banana', 105.0, 1.0),
          ('Milk', 90.0, 5.0),
        ]) {
          await log.logEntry(
            NewMealEntry(
              name: name,
              meal: Meal.breakfast,
              day: day,
              portionUnit: 'katori',
              portionCount: 1,
              oilLevel: OilLevel.home,
              grams: 150,
              kcal: kcal,
              proteinG: protein,
              carbsG: kcal * 0.12,
              fatG: kcal * 0.03,
              source: EntrySource.search,
            ),
          );
        }
        for (var i = 0; i < 3; i++) {
          await log.addWater(day: day);
        }
      },
    );
    await film.to(2);
    await film.roll(0.9);
    await film.press(find.text('Log food').hitTestable());
    await film.roll(1.3);
    await film.press(find.byTooltip('Add Phulka / Plain Roti').hitTestable());
    await film.roll(0.7);
    await film.press(find.text('Lentils & beans').hitTestable());
    await film.roll(0.7);
    await film.press(
      find.byTooltip('Add Toor Dal Tadka (Home Style)').hitTestable(),
    );
    await film.roll(0.8);
    await film.press(find.text('Done').hitTestable());
    await film.roll(3.4);
    film.wrap();
  }, hour: 13);
}
