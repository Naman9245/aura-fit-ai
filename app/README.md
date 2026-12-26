# AURA FIT AI: the Flutter app

Android first, offline first: every screen reads and writes the phone's own database (Drift), and sync copies it to the Supabase account. The [root README](../README.md) has the features, the architecture and what's left.

<p align="center">
  <picture>
    <source media="(max-width: 640px)" srcset="../docs/pictures/four-tabs-tall.webp">
    <img src="../docs/pictures/four-tabs.webp" width="880" alt="Today: 739 kcal left, with Josh standing on the bar under it. Train: Upper Body B, with the week above it and Josh lifting. Food: What did you eat? with Josh looking over the edge of the card. Progress: a 12-day streak, with Josh on the road to day 60.">
  </picture>
</p>

## Where things are

| Path | What it holds |
|------|---------------|
| `lib/core/` | The theme (`aura_colors.dart`, `aura_type.dart`), the router, links, formatting, `error_reporter.dart` |
| `lib/buddies/` | Josh and Jeet. `shape.dart` is how they're built, `buddy.dart` one of them alive (springs, limbs, face), `moves.dart` and `scenes.dart` what they do, `play.dart` runs it, `stage.dart` and `stages.dart` are where they stand, `gaze.dart` what they look at, and `art.dart` draws them with `shaders/buddy.glsl` (a version for each of them, and for what they carry) |
| `lib/models/options.dart` | Every fixed choice, stored by the string the server also allows |
| `lib/data/db/` | The Drift tables (schema v9), matching `supabase/migrations/` |
| `lib/data/sync/` | The sync engine: push dirty rows, pull by `seq`, per table |
| `lib/data/profile_repository.dart` | Onboarding, goals, weigh-ins and the training setup |
| `lib/data/log_repository.dart` | Meals, water, steps (typed and from the phone), saved meals |
| `lib/data/food_repository.dart` | The food list and its sync with the server's |
| `lib/data/food_search.dart` | Finding a food by what's typed: which name counts for how much, spelling folded, near misses |
| `lib/data/workout_repository.dart` | Finished workouts and the sets done in them |
| `lib/data/providers.dart` | The Riverpod providers the screens watch |
| `lib/services/targets.dart` | The calorie maths, formulas v1 and v2, with the safe floor |
| `lib/services/day_targets.dart` | The targets of any one day: the goal it had, after weekend flex. Whatever shows a day's target takes it from here |
| `lib/services/goals.dart` | Today's goals and what Josh or Jeet says about them |
| `lib/services/streak.dart` | The streak's rule: days in a row with water, steps and weight |
| `lib/services/today.dart` | Which day it is, for screens left open over midnight |
| `lib/services/coach_rules.dart` | The calm feedback |
| `lib/services/next_meal.dart` | The next meal: three everyday meals that fit what's left, by diet |
| `lib/services/egg.dart` | The one Egg page's rules: the ways an egg is made, what a search asks of it, the last one had, and what it adds to the diary |
| `lib/services/food_families.dart` | Chicken and paneer: their foods under headings, and which searches call them up |
| `lib/services/dish_builder.dart` | Building an omelette, chicken or paneer from what went in, and reading a built dish's name back |
| `lib/services/home_widget.dart` | The bridge to the home-screen widget: today's numbers out, with two weeks of calories for when the app stays closed, and its taps in |
| `lib/services/workouts.dart` | The 115 exercises, the weekly plans by place, experience and days, and the person's own changes (`Routine`) |
| `lib/services/step_counter.dart` | The bridge to the phone's step count (Play services' recording and the step sensor) |
| `lib/services/meal_text_parser.dart` | Typed meals: `parse-meal`, then matching against the food list |
| `lib/services/data_export.dart` | The JSON and CSV export |
| `lib/services/day_steps.dart` | A day's steps, from what was typed and every phone's count |
| `lib/features/startup/start_up.dart` | Opens the app, or says that the diary didn't open |
| `lib/services/rounding.dart` | Rounding that matches Python's `round()` |
| `lib/features/opening/` | How the app arrives: `shutter.dart` brings the whole app down like a shutter, and `opening.dart` is the short one at every start |
| `lib/features/story/` | The first opening: `story.dart` runs it scene by scene on `story_stage.dart`, `story_screen.dart` and its pages draw what's round them, `story_questions.dart` is the six questions, and `handover_screen.dart` is day 60 |
| `lib/features/onboarding/`, `targets/`, `profile/`, `account/` | The answers and their limits, the plan and how it was worked out, My details, sign-in and the account sheet |
| `lib/features/shell/` | The four tabs (Today, Train, Food, Progress), the draggable tab pill and the Yesterday/Today switch they share |
| `lib/features/today/` | Today: the calories left with Josh on them, today's goals, water, steps, protein, weight, the next meal; and their sheets |
| `lib/features/food/` | Food: type a meal for AI, search, saved meals, quick add, and the day's meals to edit |
| `lib/features/nutrition/` | The meal logger: search results, the portion wheel, oil, macros; the Egg page (`log_meal_egg.dart`); the chicken and paneer cards and builders (`log_meal_families.dart`) |
| `lib/features/train/` | Train: the training setup, the week strip, the day's exercises, the workout screen, editing a workout and the exercise picker, steps |
| `lib/features/progress/` | Progress: the road to day 60 (`road.dart`), what today still needs (`needs.dart`), the calendar with its bars (`calendar.dart`), the weight trend, and the streak (`streak.dart`: who's here, the handover, the streak you go for) |
| `lib/widgets/buddy_host.dart` | Puts Josh or Jeet on a screen, with what he says beside him, and lets a sheet borrow him |
| `lib/widgets/keys.dart`, `cards.dart`, `sheet.dart`, `wheels.dart`, `aura_icon.dart` | Buttons and chips, cards and rows, sheets, number wheels, and the app's own icons |
| `lib/widgets/motion.dart` | The shared motion: cards that rise in, numbers that count, bars that fill, presses; all still when the phone asks for less motion |
| `lib/widgets/portion_wheel_picker.dart` | The unit chips and number strip for portions, and how amounts read ("2 eggs + gravy", "1 small bowl" for a katori) |
| `android/app/src/main/kotlin/.../MainActivity.kt` | The share, steps, speech, files and widget channels |
| `android/app/src/main/kotlin/.../TodayWidget.kt` | The home-screen widget, drawn from the numbers the app last sent |
| `android/app/src/main/kotlin/.../StepCounter.kt` | Play services' step recording, and the step sensor's readings every 15 minutes through WorkManager |
| `android/app/proguard-rules.pro` | What R8 must keep in release builds (WorkManager's database) |
| `tool/build_food_catalogue.py` | The food list: the seed, later fixes (`LATER_FIXES`) and added foods (`ADDED_FOODS`), written to `assets/foods.json` |
| `tool/dish_recipes.py`, `dish_ingredients.py` | Dishes written as their recipes, and what each ingredient holds: a dish's numbers are worked out from these. Run the first to print every dish |
| `tool/screenshots_test.dart` | Draws every screen, at normal and large text |
| `tool/story_frames_test.dart` | Plays the opening, day 60 and the start of the app, frame by frame, to `build/story/` |
| `tool/film.dart` | What the films share: opens the app and moves it on frame by frame. `tool/story_frames_test.dart` and `tool/clips/` use it |
| `tool/render_buddies_test.dart` | Draws Josh and Jeet in poses and through their scenes, to `build/buddies/` |
| `tool/readme_pictures.py` | Makes [the README's pictures](#the-readmes-pictures), from the pages, `tool/readme_art_test.dart` and `tool/clips/` |
| `tool/time_buddies.py` | Times the drawing of Josh and Jeet on a connected phone's graphics chip, off the screen, and compares the pictures with the last kept run |
| `tool/build_fonts.py` | Cuts the fonts down to the letters and widths the app uses |
| `tool/render_icon_test.dart` | Draws the launcher icon, and the two of them for the home-screen widget |

## Commands

```bash
flutter test                                # every test
flutter test test/monkey_test.dart          # random taps through the whole app; MONKEY_SEEDS and MONKEY_STEPS for more
flutter test tool/screenshots_test.dart     # screenshots to build/screenshots/
flutter test tool/story_frames_test.dart    # the opening's frames to build/story/
flutter test tool/render_buddies_test.dart  # Josh and Jeet to build/buddies/
python tool/readme_pictures.py              # the README's pictures to docs/pictures/
dart run build_runner build                 # after changing a Drift table
dart format lib test tool                   # CI fails on unformatted code
python tool/build_food_catalogue.py         # after changing the food lists
```

## Josh and Jeet

- **A new move** is a `Scene`: write it in the order it happens, and `yield` how long to wait, or what to wait for. Get ready, go fast, overshoot, settle.
- **A scene that waits for a tap** says so with `yield* untilTapped(play, …)`, and what he does meanwhile goes in the brackets. The screen passes its taps on to `Play.tapped` and shows a `TapHint` while `play.waiting`. The opening and day 60 go this way; the short opening at every other start doesn't wait.
- **On a screen**, use `BuddyHost` with a `StandStage` (all of him, on a bar), a `LedgeStage` (looking over an edge) or a `SoloStage` (on his own).
- **In tests** they aren't drawn (`test/flutter_test_config.dart` sees to it), so screens settle. The opening moves for ever: open it with `still: true`, or play it frame by frame as `test/features/intro_test.dart` does.
- **Less motion** shows every scene where it ends (`Stage.settle`), so a scene that's a step on the way to something must finish by itself.

## The README's pictures

Every picture in the root README is drawn by the app's own code in tests, with made-up data: nothing in them comes from anyone's phone. After changing how something looks, make them again (it needs Pillow: `pip install pillow`):

```bash
python tool/readme_pictures.py            # all of them, in about ten minutes
python tool/readme_pictures.py pages      # only the pages, or art, or clips
```

- **A card** shows one part of the app, with pages from `tool/screenshots_test.dart`. `CARDS` in the script says which ones, and what they're called. The README shows its `-tall` version on a phone.
- **A clip** is a test in `tool/clips/`: `film.roll` films, and `film.press` taps and shows where. A long one is filmed in parts, side by side, and `CLIPS` puts them together. People who have motion turned off see its `-still`.
- **The banner, Josh and Jeet** come from `tool/readme_art_test.dart`.

## Crash reports

Release builds send crashes to Firebase Crashlytics when `android/app/google-services.json` is present (download it from the Firebase console; it's gitignored). Without it, the app builds and runs the same, with crash reports off. Only `lib/core/error_reporter.dart` may talk to Firebase, and it sends where the error happened, its type and the stack, never its message. A test enforces both.

## Sending a build to testers

```bash
flutter build apk --release --split-per-abi -P testKey=true --dart-define-from-file=env/supabase.json
```

Send `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. `-P testKey=true` signs it with this computer's own test key. Android only updates an app with one signed by the same key, so build every update on the same computer, and keep the flag even once there's an upload key. Testers reinstall once when they move to Google Play.

A release never takes the test key by itself: without the flag and without the upload key, the build stops and says so.

After adding a native Android library, install a release build on a real phone and open it: R8 can strip classes that only the library reaches, which tests never see.

## Releasing to Google Play

Play takes an app bundle signed with the upload key. The key stays out of git; lose it and Play support has to reset it, which takes days, so keep two backups.

1. Once, make the upload key somewhere outside the repo, and note its SHA-1 for Google sign-in:

   ```bash
   keytool -genkey -v -keystore C:/Users/<you>/keys/aurafit-upload.jks -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   keytool -list -v -keystore C:/Users/<you>/keys/aurafit-upload.jks -alias upload
   ```

2. Once, write `android/key.properties` (gitignored):

   ```properties
   storeFile=C:/Users/<you>/keys/aurafit-upload.jks
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```

   A bundle is only ever signed with this key. If the file isn't there, or isn't complete, step 4 stops before it builds anything.

3. Every release, raise `version:` in `pubspec.yaml`. The number after `+` is Play's version code and must go up with every upload.
4. Build the bundle and upload `build/app/outputs/bundle/release/app-release.aab`:

   ```bash
   flutter build appbundle --release --dart-define-from-file=env/supabase.json
   ```

   Before uploading, check which key signed it. The SHA-256 here has to be the upload key's from step 1:

   ```bash
   keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
   ```

5. After the first upload, Play Console's App integrity page has two certificates: your upload key's, and Play's own app-signing key, which is the one on copies installed from Play. Add that second one's SHA-1 to Google sign-in as its own Android OAuth client. Otherwise Google sign-in fails, with no message, on those copies.
6. Fill in Play's Data safety form from [What leaves the phone](../docs/data-map.md).

`targetSdk` comes from Flutter (36 on Flutter 3.47.9). The launcher icon is drawn by `tool/render_icon_test.dart`; after changing it, run that test and `dart run flutter_launcher_icons`.

To change the database schema, bump `schemaVersion` in `lib/data/db/app_database.dart`, add a migration step, then run `dart run drift_dev make-migrations` so the new step gets a generated test. Add the matching SQL migration in `supabase/migrations/`.
