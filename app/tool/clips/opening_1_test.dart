// The README's clip of the opening, part 1: Josh on the treadmill, and Jeet
// joins him. The parts film side by side:
//
//   flutter test tool/clips
import 'package:aurafit/core/router.dart';

import '../film.dart';

void main() {
  onFilm('opening_1', (tester, film) async {
    await openApp(tester, at: Routes.intro);
    await film.roll(2); // Want to get fit?
    await film.press();
    for (var i = 0; i < 2; i++) {
      await film.toHold();
      await film.tap();
    }
    await film.roll(2); // My bro is right.
    await film.press();
    film.wrap();
  });
}
