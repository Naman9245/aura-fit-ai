// The README's clip of a day that comes to count: the last of the three goes
// in, and Josh runs on along the road.
//
//   flutter test tool/clips
import 'package:aurafit/core/router.dart';
import 'package:aurafit/features/progress/needs.dart';
import 'package:flutter_test/flutter_test.dart';

import '../film.dart';

void main() {
  onFilm('streak_day', (tester, film) async {
    await openApp(
      tester,
      at: Routes.progress,
      plan: true,
      days: 10,
      today: false,
    );
    await film.to(2);
    await film.roll(1);
    await film.press(
      find.descendant(of: find.byType(NeedsRow), matching: find.text('Weight')),
    );
    await film.roll(1.9);
    await film.press(find.text('Save weight').hitTestable());
    await film.roll(3.6);
    film.wrap();
  });
}
