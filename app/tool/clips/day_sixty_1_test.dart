// The README's clip of day 60, part 1: Josh is off on his break.
import 'package:aurafit/core/router.dart';

import '../film.dart';

void main() {
  onFilm('day_sixty_1', (tester, film) async {
    await openApp(tester, at: Routes.today, plan: true, days: 60);
    await film.to(1.2);
    await film.roll(2.2); // 60 days!
    await film.press();
    await film.roll(1.7); // I'm off on a break!
    await film.press();
    film.wrap();
  });
}
