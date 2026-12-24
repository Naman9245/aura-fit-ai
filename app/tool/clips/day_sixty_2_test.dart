// The README's clip of day 60, part 2: a high five, and the app is Jeet's.
import 'package:aurafit/core/router.dart';
import 'package:flutter_test/flutter_test.dart';

import '../film.dart';

void main() {
  onFilm('day_sixty_2', (tester, film) async {
    await openApp(tester, at: Routes.today, plan: true, days: 60);
    for (var i = 0; i < 2; i++) {
      await film.toHold();
      await film.tap();
    }
    await film.roll(3.4);
    await film.press(find.text('Let’s go, Jeet!').hitTestable());
    await film.roll(4);
    film.wrap();
  });
}
