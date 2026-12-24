// The README's clip of the opening, part 2: Jeet leans on the wrong button.
import 'package:aurafit/core/router.dart';

import '../film.dart';

void main() {
  onFilm('opening_2', (tester, film) async {
    await openApp(tester, at: Routes.intro);
    for (var i = 0; i < 7; i++) {
      await film.toHold();
      await film.tap();
    }
    await film.roll(1.8); // It's easy, just...
    await film.press();
    await film.roll(2.2); // Whoa, whoa, whoa!
    await film.press();
    film.wrap();
  });
}
