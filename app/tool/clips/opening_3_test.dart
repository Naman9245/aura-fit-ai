// The README's clip of the opening, part 3: into the glass.
import 'package:aurafit/core/router.dart';

import '../film.dart';

void main() {
  onFilm('opening_3', (tester, film) async {
    await openApp(tester, at: Routes.intro);
    for (var i = 0; i < 9; i++) {
      await film.toHold();
      await film.tap();
    }
    await film.roll(1.7); // SMACK!
    await film.press();
    film.wrap();
  });
}
