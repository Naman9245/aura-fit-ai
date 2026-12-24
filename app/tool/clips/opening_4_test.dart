// The README's clip of the opening, part 4: hello from Josh.
import 'package:aurafit/core/router.dart';

import '../film.dart';

void main() {
  onFilm('opening_4', (tester, film) async {
    await openApp(tester, at: Routes.intro);
    for (var i = 0; i < 10; i++) {
      await film.toHold();
      await film.tap();
    }
    await film.roll(2.6); // Hi, I'm Josh.
    film.wrap();
  });
}
