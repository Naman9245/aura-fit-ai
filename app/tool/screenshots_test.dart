import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aurafit/app.dart';
import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/features/startup/start_up.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/data_export.dart';
import 'package:aurafit/services/meal_text_parser.dart';
import 'package:aurafit/services/step_counter.dart';
import 'package:aurafit/services/workouts.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/helpers/app_harness.dart' show belongsTo;
import '../test/helpers/fake_account_service.dart';
import '../test/helpers/fake_sync_remote.dart';
import '../test/helpers/streak_days.dart';

// Draws every screen on a phone-sized screen with the phone's real font,
// at normal and large text, to look the app over without a phone:
//
//   flutter test tool/screenshots_test.dart
//
// The pictures land in build/screenshots/.

// For a quick look, draw them smaller, or only at one text size:
//
//   SHOTS_SHARP=1.4 SHOTS_TEXT=1 flutter test tool/screenshots_test.dart

const _out = 'build/screenshots';
final _app = GlobalKey();
final double _sharp =
    double.tryParse(Platform.environment['SHOTS_SHARP'] ?? '') ?? 2.625;
final String? _onlyText = Platform.environment['SHOTS_TEXT'];

/// The phone's size: SHOTS_SIZE=360x640 for a small one.
final _phone = () {
  final wanted = (Platform.environment['SHOTS_SIZE'] ?? '411x914').split('x');
  return Size(double.parse(wanted[0]), double.parse(wanted[1]));
}();

void main() {
  // SHOTS_SIZE=320x640 SHOTS_TEXT=2 draws just the four tabs at 200%.
  if (_onlyText == '2') {
    for (final streak in [0, 72]) {
      final name = streak == 0 ? 'josh' : 'jeet';
      _look('$name tabs at double size', (tester) async {
        final now = DateTime(2026, 11, 26, 13);
        await withClock(Clock.fixed(now), () async {
          await _tabs(tester, 2, now, streak: streak);
          for (final tab in AppTab.values) {
            if (tab != AppTab.today) await _tapTab(tester, tab.label);
            await _shot(tester, '${name}_${tab.name}_200');
          }
        });
      });
    }
    return;
  }

  for (final (scale, suffix) in [
    if (_onlyText != '1.3') (1.0, ''),
    if (_onlyText != '1') (1.3, '_large_text'),
  ]) {
    _look('questions$suffix', (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 11, 22, 9)), () async {
        await _still(tester);
        await _pump(tester, scale, startAt: Routes.intro);
        await _shot(tester, '01_hello$suffix');
        await _tap(tester, 'Let’s go');
        await _shot(tester, '02_goal$suffix');
        await _tap(tester, 'Lose fat');
        await _shot(tester, '03_birth_date$suffix');
        await _keys(tester, '1051996');
        await _shot(tester, '03a_birth_date_typed$suffix');
        await _tap(tester, 'Continue');
        await _shot(tester, '04_sex$suffix');
        await _tap(tester, 'Female');
        await _keys(tester, '300');
        await _shot(tester, '05_body_wrong$suffix');
        await _tap(tester, 'Use feet');
        await _keys(tester, '5150');
        await _shot(tester, '05a_body_feet$suffix');
      });
    });

    _look('plan and streak$suffix', (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 11, 22, 9)), () async {
        await _still(tester);
        await _pump(tester, scale, startAt: Routes.intro);
        await _tap(tester, 'Let’s go');
        await _tap(tester, 'Lose fat');
        await _keys(tester, '1051996');
        await _tap(tester, 'Continue');
        await _tap(tester, 'Female');
        await _keys(tester, '15550');
        await _shot(tester, '05b_body$suffix');
        await _tap(tester, 'Continue');
        await _shot(tester, '06_activity$suffix');
        await _tap(tester, 'Mostly sitting');
        await _shot(tester, '07_diet$suffix');
        await _tap(tester, 'Vegetarian');
        await _shot(tester, '08_plan$suffix');
        await _tap(tester, 'Start my journey');
        await _shot(tester, '09_streak$suffix');
        await _tap(tester, 'Let’s go!');
        await _shot(tester, '10_first_today$suffix');
      });
    });

    _look('today$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now);
        await _shot(tester, '20_today$suffix');
        await _scroll(tester, -560);
        await _shot(tester, '21_today_more$suffix');
        await _scroll(tester, -900);
        await _shot(tester, '21a_today_end$suffix');
      });
    });

    _look('progress$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now);
        await _tapTab(tester, 'Progress');
        await _shot(tester, '24_progress$suffix');
        await _scroll(tester, -620);
        await _shot(tester, '25_progress_weight$suffix');
        await tester.tap(
          find.bySemanticsLabel('24 November: counts for your streak'),
        );
        await tester.pumpAndSettle();
        await _shot(tester, '24a_progress_day$suffix');
      });
    });

    // The streak on its first day, with today still to finish, after a
    // missed day, and started again in Jeet's app.
    for (final (name, runs, today) in <(String, List<(int, int)>, bool)>[
      ('new', [], false),
      ('pending', [(1, 12)], true),
      ('broken', [(3, 9)], false),
      ('jeet', [(1, 2), (4, 64)], true),
    ]) {
      _look('streak $name$suffix', (tester) async {
        final now = DateTime(2026, 11, 26, 18);
        await withClock(Clock.fixed(now), () async {
          // ignore: invalid_use_of_visible_for_testing_member, this is a test
          SharedPreferences.setMockInitialValues({
            'handover_seen': name == 'jeet',
          });
          await _still(tester);
          await _pump(
            tester,
            scale,
            startAt: Routes.today,
            seed: (db) async {
              await _seedPlan(db);
              final log = LogRepository(db);
              final day = DateTime(now.year, now.month, now.day);
              await log.deleteWeightLog((await log.getDay(day)).weightLog!);
              for (final (ago, days) in runs) {
                await logStreak(
                  db,
                  last: DateTime(now.year, now.month, now.day - ago),
                  days: days,
                );
              }
              if (!today) return;
              await log.addWater(day: day);
              await log.setStepsForDay(day: day, steps: 6400);
            },
          );
          await _shot(tester, '27_${name}_today$suffix');
          await _tapTab(tester, 'Progress');
          await _shot(tester, '27_${name}_road$suffix');
          await _scroll(tester, -620);
          await _shot(tester, '27_${name}_calendar$suffix');
        });
      });
    }

    _look('train$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now);
        await _tapTab(tester, 'Train');
        await _shot(tester, '26_train$suffix');
        await tester.tap(find.bySemanticsLabel(RegExp('^sunday')));
        await _shot(tester, '26z_train_rest$suffix');
        await tester.tap(find.bySemanticsLabel(RegExp('^thursday')));
        await tester.pumpAndSettle();
        await _scroll(tester, -560);
        await _shot(tester, '26a_train_exercises$suffix');
        await _scroll(tester, 900);
        await tester.tap(find.byTooltip('Your training').last);
        await _shot(tester, '26d_training_sheet$suffix');
      });
    });

    _look('workout$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now);
        await _tapTab(tester, 'Train');
        await _tap(tester, 'Edit workout');
        await _shot(tester, '26b_edit_workout$suffix');
        await _tap(tester, 'Add exercise');
        await _shot(tester, '26c_exercise_picker$suffix');
        Navigator.of(tester.element(find.text('Add an exercise'))).pop();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await _tap(tester, 'Start workout');
        await _shot(tester, '27_workout$suffix');
        await tester.tap(find.bySemanticsLabel('Mark set 1 done').first);
        await tester.pumpAndSettle();
        await _shot(tester, '27a_workout_rest$suffix');
        await tester.tap(find.byTooltip(RegExp('^How to do')).first);
        await _shot(tester, '27b_how_to$suffix');
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await tester.pumpAndSettle();
        await _tap(tester, 'Finish early');
        await _shot(tester, '27c_workout_done$suffix');
      });
    });

    _look('open workout$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now, openWorkout: true);
        await _shot(tester, '28_open_workout_today$suffix');
        await _tapTab(tester, 'Train');
        await _shot(tester, '28a_open_workout_train$suffix');
        await _tap(tester, 'Start workout');
        await _shot(tester, '28b_open_workout_asks$suffix');
        await _tap(tester, 'Don’t save it');
        await _shot(tester, '28c_more_weight$suffix');
        await tester.tap(find.bySemanticsLabel('Mark set 1 done').first);
        await tester.pumpAndSettle();
        await _shot(tester, '28d_more_weight_rest$suffix');
      });
    });

    // Past day 60: the same pages in Jeet's letters, with him on them.
    _look('jeet$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now, streak: 72);
        await _shot(tester, '60_jeet_today$suffix');
        await _scroll(tester, -560);
        await _shot(tester, '60a_jeet_today_more$suffix');
        await _tapTab(tester, 'Food');
        await _shot(tester, '61_jeet_food$suffix');
        await tester.tap(find.byTooltip('Speak your meal'));
        await _shot(tester, '61a_jeet_who_listens$suffix');
        await _tap(tester, 'Not now');
        await _tapTab(tester, 'Progress');
        await _shot(tester, '62_jeet_progress$suffix');
        await _tapTab(tester, 'Train');
        await _shot(tester, '63_jeet_train$suffix');
        await _tap(tester, 'Start workout');
        await tester.tap(find.bySemanticsLabel('Mark set 1 done').first);
        await _shot(tester, '64_jeet_workout$suffix');
        await _tap(tester, 'Finish early');
        await _shot(tester, '65_jeet_workout_done$suffix');
      });
    });

    _look('jeet open workout$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now, streak: 72, openWorkout: true);
        await _shot(tester, '65a_jeet_open_workout$suffix');
      });
    });

    _look('jeet more$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now, streak: 72, flex: true);
        await _targets(tester);
        await _shot(tester, '66_jeet_targets$suffix');
        await _toCard(tester, 'Weekend flex');
        await _shot(tester, '66a_jeet_flex$suffix');
        await _tap(tester, 'Save my plan');
        await _shot(tester, '67_jeet_sign_in$suffix');
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await _tapTab(tester, 'Food');
        await _openSearch(tester);
        await tester.enterText(_search, 'egg');
        await _tap(tester, 'Egg');
        await _shot(tester, '68_jeet_egg$suffix');
        await _tap(tester, 'Omelette');
        await _tap(tester, 'Masala');
        await _shot(tester, '68a_jeet_omelette$suffix');
      });
    });

    _look('food$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now);
        await _tapTab(tester, 'Food');
        await _shot(tester, '22_food$suffix');
        await tester.tap(find.byTooltip('Speak your meal'));
        await _shot(tester, '22a_who_listens$suffix');
        await _tap(tester, 'Not now');
        await _scroll(tester, -560);
        await _shot(tester, '23_food_meals$suffix');
      });
    });

    _look('logging$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now);
        await _tapTab(tester, 'Food');
        await _openSearch(tester);
        await _shot(tester, '30_log_start$suffix');
        await tester.enterText(_search, 'egg');
        await _shot(tester, '31_log_search$suffix');
        await tester.enterText(_search, 'jeera aloo');
        await _tap(tester, 'Jeera Aloo');
        await _shot(tester, '34_dish$suffix');
        await tester.tapAt(const Offset(20, 10));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Add Jeera Aloo').first);
        await _shot(tester, '35_tray$suffix');
      });
    });

    // When the diary on the phone won't open.
    _look('start$suffix', (tester) async {
      await _loadFonts();
      Future<void> page(Widget page, String name) async {
        tester.view
          ..physicalSize = const Size(1080, 2400)
          ..devicePixelRatio = 2.625;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(RepaintBoundary(key: _app, child: page));
        await tester.pump(const Duration(milliseconds: 300));
        await _shot(tester, name, settle: false);
      }

      await page(const StillOpeningPage(), '70_still_opening$suffix');
      for (final attempt in [1, 2]) {
        await page(
          DiaryClosedPage(
            key: ValueKey(attempt),
            attempt: attempt,
            share: const MethodChannelShareService(),
            onRetry: () async {},
          ),
          '71_diary_closed_$attempt$suffix',
        );
      }
    });

    // The one Egg page, each way it's made.
    _look('egg$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 9);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now);
        await _tapTab(tester, 'Food');
        await _openSearch(tester);
        await tester.enterText(_search, 'egg');
        await _shot(tester, '31a_search_egg$suffix');
        await _tap(tester, 'Egg');
        await _shot(tester, '32_eggs$suffix');
        await _tap(tester, 'Omelette');
        await _shot(tester, '33_omelette$suffix');
        await _tap(tester, 'Masala');
        await _shot(tester, '33a_masala_omelette$suffix');
        await _tap(tester, 'Add egg whites, cheese and more');
        await _shot(tester, '33b_omelette_more$suffix');
        await _tap(tester, 'Curry');
        await _shot(tester, '33c_egg_curry$suffix');
        await _tap(tester, 'Bhurji');
        await _shot(tester, '33d_bhurji$suffix');
        // Tapping above a sheet closes it.
        await tester.tapAt(const Offset(20, 10));
        await tester.pumpAndSettle();
        await tester.enterText(_search, 'egg curry');
        await _shot(tester, '33e_search_egg_curry$suffix');
        await tester.enterText(_search, 'egg biryani');
        await _shot(tester, '33f_search_egg_biryani$suffix');
      });
    });

    _look('other ways$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now);
        await _tapTab(tester, 'Food');
        await _openSearch(tester);
        await tester.enterText(_search, 'qwerty');
        await _shot(tester, '36_no_match$suffix');
        await _tap(tester, 'Saved');
        await _shot(tester, '37_saved$suffix');
        await _tap(tester, 'Quick add');
        await _shot(tester, '38_quick_add$suffix');
        await _tap(tester, 'AI');
        await tester.enterText(
          find.byType(TextField).first,
          '2 rotis, 1 bowl of dal, special curry',
        );
        await _tap(tester, 'Read it');
        await _shot(tester, '39_check$suffix');
        await _scroll(tester, -400);
        await _shot(tester, '39a_check_more$suffix');
        await tester.pageBack();
        await tester.pumpAndSettle();
        await _tapTab(tester, 'Today');
        await tester.ensureVisible(find.text('Weight'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('of 2.24 L').first);
        await _shot(tester, '40_water$suffix');
        await tester.tapAt(const Offset(20, 10));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Weight'));
        await tester.tap(find.text('Weight'));
        await _shot(tester, '41_weigh_in$suffix');
      });
    });

    // Counted by the phone, corrected, removed, and counted again.
    _look('steps$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        // ignore: invalid_use_of_visible_for_testing_member, this is a test
        SharedPreferences.setMockInitialValues({});
        await _still(tester);
        await _pump(
          tester,
          scale,
          startAt: Routes.today,
          seed: _seedPlan,
          steps: const _Phone(5240),
        );
        Future<void> look(String at) async {
          await tester.ensureVisible(find.text('Steps').last);
          await tester.pumpAndSettle();
          await _shot(tester, '42_steps_$at$suffix');
          await tester.tap(find.text('Steps').last);
          await tester.pumpAndSettle();
          await _shot(tester, '42_steps_${at}_sheet$suffix');
        }

        await look('counted');
        await _tap(tester, 'Remove steps');
        await look('removed');
        await _tap(tester, 'Use my phone’s count');
        await look('again');
      });
    });

    _look('account$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now);
        await tester.tap(find.byTooltip(RegExp('^Account')).first);
        await _shot(tester, '50_account_local$suffix');
        await _tap(tester, 'My details');
        await _shot(tester, '51_my_details$suffix');
        await _tap(tester, 'Goal');
        await _shot(tester, '52_edit_goal$suffix');
        await tester.tapAt(const Offset(200, 8));
        await tester.pumpAndSettle();
        await _tap(tester, 'Height');
        await _shot(tester, '53_edit_height$suffix');
        await tester.tapAt(const Offset(200, 8));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await _targets(tester);
        await _shot(tester, '54_targets$suffix');
        await _tap(tester, 'How we calculated this');
        await _shot(tester, '55_how$suffix');
        await _scroll(tester, -900);
        await _shot(tester, '55a_how_more$suffix');
        await tester.pageBack();
        await tester.pumpAndSettle();
      });
    });

    // Weekend flex: on for weeks, turned on today, and with no room for it.
    _look('weekend flex$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now, flex: true);
        await _targets(tester);
        await _shot(tester, '54a_targets_flex$suffix');
        await _toCard(tester, 'Weekend flex');
        await _shot(tester, '54b_flex_card$suffix');
        await _tap(tester, 'How we calculated this');
        await _toCard(tester, '5. Weekend flex');
        await _shot(tester, '55b_how_flex$suffix');
        await tester.pageBack();
        await tester.pumpAndSettle();
        await _tap(tester, 'Change my details');
        await _shot(tester, '51a_my_details_flex$suffix');
      });
    });

    _look('weekend flex, just on$suffix', (tester) async {
      for (final (day, name) in [(26, 'thursday'), (28, 'saturday')]) {
        final now = DateTime(2026, 11, day, 13);
        await withClock(Clock.fixed(now), () async {
          await _tabs(tester, scale, now);
          await _targets(tester);
          await _toCard(tester, 'Weekend flex');
          await tester.tap(find.byType(Switch));
          await _toCard(tester, 'Weekend flex');
          await _shot(tester, '54c_flex_from_$name$suffix');
          await tester.pumpWidget(const SizedBox());
        });
      }
    });

    _look('weekend flex, no room$suffix', (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 11, 26, 13)), () async {
        await _still(tester);
        await _pump(
          tester,
          scale,
          startAt: Routes.targets,
          seed: (db) => ProfileRepository(db).saveProfile(
            ProfileAnswers(
              goal: GoalType.loseFat,
              birthDate: DateTime(1996, 5, 10),
              sex: Sex.female,
              heightCm: 155,
              weightKg: 50,
              activity: ActivityLevel.sedentary,
            ),
          ),
        );
        await _toCard(tester, 'Weekend flex');
        await _shot(tester, '54d_flex_no_room$suffix');
      });
    });

    _look('weekend flex, sunday$suffix', (tester) async {
      final now = DateTime(2026, 11, 29, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now, flex: true);
        await _shot(tester, '20a_today_flex_sunday$suffix');
        await _targets(tester);
        await _toCard(tester, 'Weekend flex');
        await _shot(tester, '54e_flex_sunday$suffix');
      });
    });

    _look('signing in$suffix', (tester) async {
      final now = DateTime(2026, 11, 26, 13);
      await withClock(Clock.fixed(now), () async {
        await _tabs(tester, scale, now);
        await _targets(tester);
        await _tap(tester, 'Save my plan');
        await _shot(tester, '56_sign_in$suffix');
        await tester.tap(find.byType(Checkbox));
        await tester.enterText(_field('Email'), 'priya@example.com');
        await tester.enterText(_field('Password'), 'long-enough-password');
        await _shot(tester, '57_sign_in_filled$suffix');
        await _tap(tester, 'Create account');
        await tester.enterText(_field('Code'), FakeAccountService.code);
        await _shot(tester, '58_code$suffix');
        await _tap(tester, 'Confirm');
        await _scroll(tester, 600);
        await tester.tap(find.byTooltip('Account').last);
        await _shot(tester, '59_account$suffix');
        await _tap(tester, 'Delete account');
        await _shot(tester, '59f_delete_account$suffix');
        await _tap(tester, 'Cancel');
        await _tap(tester, 'Sign out');
        await _shot(tester, '59a_sign_out$suffix');
      });
    });

    _look('a forgotten password$suffix', (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 11, 26, 13)), () async {
        await _still(tester);
        await _pump(
          tester,
          scale,
          startAt: Routes.signIn,
          startExtra: const SignInArgs(reason: SignInReason.expired),
          seed: _seedPlan,
          accounts: FakeAccountService()
            ..addAccount('priya@example.com', 'long-forgotten'),
        );
        await tester.enterText(_field('Email'), 'priya@example.com');
        await _tap(tester, 'Forgot password?');
        await tester.enterText(_field('Code'), FakeAccountService.code);
        await tester.enterText(_field('New password'), 'a-new-password');
        await _tap(tester, 'Save new password');
        await _shot(tester, '59b_keep_in_account$suffix');
      });
    });

    _look('someone else’s plan$suffix', (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 11, 26, 13)), () async {
        await _still(tester);
        await _pump(
          tester,
          scale,
          startAt: Routes.signIn,
          startExtra: const SignInArgs(reason: SignInReason.otherAccount),
          seed: _seedPlan,
        );
        await _shot(tester, '59c_other_account$suffix');
      });
    });

    _look('a deletion with no answer$suffix', (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 11, 26, 13)), () async {
        await _still(tester);
        const priya = Account(id: 'email-1', email: 'priya@example.com');
        final accounts = FakeAccountService()..signInAs(priya);
        await _pump(
          tester,
          scale,
          startAt: Routes.targets,
          seed: (db) async {
            await _seedPlan(db);
            await belongsTo(db, priya);
          },
          accounts: accounts,
          remote: FakeSyncRemote(),
        );
        accounts.loseAnswers = true;
        await tester.tap(find.byTooltip('Account').last);
        await _tap(tester, 'Delete account');
        await _tap(tester, 'Delete everything');
        await _shot(tester, '60_deletion_unknown$suffix');
        await _tap(tester, 'OK');
        await _shot(tester, '60a_deletion_unknown_account$suffix');
        accounts.expire();
        await _shot(tester, '60b_deletion_signed_out$suffix');
        await _tap(tester, 'Sign in to check');
        await _shot(tester, '60c_deletion_sign_in$suffix');
      });
    });

    _look('what the account won’t take$suffix', (tester) async {
      await withClock(Clock.fixed(DateTime(2026, 11, 26, 13)), () async {
        await _still(tester);
        const priya = Account(id: 'email-1', email: 'priya@example.com');
        await _pump(
          tester,
          scale,
          startAt: Routes.today,
          seed: (db) async {
            await _seedPlan(db);
            await belongsTo(db, priya);
            final logs = LogRepository(db);
            await logs.logEntry(
              NewMealEntry(
                name: 'Rajma chawal',
                meal: Meal.lunch,
                day: DateTime(2026, 11, 26),
                grams: 350,
                kcal: 520,
                proteinG: 18,
                carbsG: 80,
                fatG: 12,
                source: EntrySource.search,
              ),
            );
            await logs.addWater(day: DateTime(2026, 11, 26));
          },
          accounts: FakeAccountService()..signInAs(priya),
          remote: FakeSyncRemote()
            ..refuse = (table, _) =>
                table == 'meal_entries' || table == 'health_samples',
        );
        await tester.pump(const Duration(seconds: 6));
        await _shot(tester, '61_account_dot$suffix');
        await tester.tap(
          find.byTooltip('Account: 2 entries aren’t saved in it'),
        );
        await _shot(tester, '61a_refused_account$suffix');
        await _tap(tester, '2 entries aren’t in your account');
        await _shot(tester, '61b_refused$suffix');
      });
    });

    for (final (name, failed) in [
      ('62_diary_unread', true),
      ('62a_diary_stale', false),
    ]) {
      _look('$name$suffix', (tester) async {
        final now = DateTime(2026, 11, 26, 13);
        await withClock(Clock.fixed(now), () async {
          await _still(tester);
          await _pump(
            tester,
            scale,
            startAt: Routes.today,
            seed: _seedPlan,
            log: (db) => _Unread(db, after: failed ? 0 : 1),
          );
          await _shot(tester, '$name$suffix');
        });
      });
    }

    for (final offline in [false, true]) {
      final name = offline ? '59e_no_connection' : '59d_looking_for_plan';
      _look('$name$suffix', (tester) async {
        await withClock(Clock.fixed(DateTime(2026, 11, 26, 13)), () async {
          await _still(tester);
          const priya = Account(id: 'email-1', email: 'priya@example.com');
          final remote = FakeSyncRemote()..offline = offline;
          if (!offline) remote.held = Completer();
          await _pump(
            tester,
            scale,
            startAt: Routes.yourPlan,
            seed: (db) => belongsTo(db, priya),
            accounts: FakeAccountService()..signInAs(priya),
            remote: remote,
          );
          await _shot(tester, '$name$suffix');
        });
      });
    }
  }
}

/// A diary whose day can be read [after] times, and then no more.
class _Unread extends LogRepository {
  _Unread(super.db, {required this.after});

  final int after;

  @override
  Stream<DaySummary> watchDay(DateTime day) async* {
    if (after > 0) yield await getDay(day);
    // An Error isn't tried again by itself.
    throw StateError('disk');
  }
}

/// A test that draws shadows as the phone does: tests draw them as solid
/// blocks unless they're told not to.
void _look(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      try {
        await body(tester);
      } finally {
        debugDisableShadows = true;
        // A sheet left open at the end still has him.
        while (StageHand.isAway) {
          StageHand.comeBack();
        }
      }
    });

/// The way to the plan: a chip, or only its icon at large text.
Future<void> _targets(WidgetTester tester) async {
  await tester.pumpAndSettle();
  final chip = find.text('Targets');
  await tester.tap(chip.evaluate().isEmpty ? find.byTooltip('Targets') : chip);
  await tester.pumpAndSettle();
}

/// Brings [text] up the page, with what's under it.
Future<void> _toCard(WidgetTester tester, String text) async {
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text(text),
    200,
    scrollable: find.byType(Scrollable).hitTestable().first,
  );
  await Scrollable.ensureVisible(
    tester.element(find.text(text)),
    alignment: 0.12,
  );
  await tester.pumpAndSettle();
}

/// Everything where it settles: Josh and Jeet move for ever otherwise.
Future<void> _still(WidgetTester tester) async {
  await _loadFonts();
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// Taps [digits] on the questions' own number keys.
Future<void> _keys(WidgetTester tester, String digits) async {
  for (final digit in digits.split('')) {
    await tester.tap(find.bySemanticsLabel(digit).last);
    await tester.pumpAndSettle();
  }
}

/// The app at Today, with a fortnight logged, or [streak] days in a row. The
/// day-60 goodbye has been seen if it's more than that. With [flex], weekend
/// flex has been on for weeks.
Future<void> _tabs(
  WidgetTester tester,
  double scale,
  DateTime now, {
  int streak = 0,
  bool flex = false,
  bool openWorkout = false,
}) async {
  // ignore: invalid_use_of_visible_for_testing_member, this is a test
  SharedPreferences.setMockInitialValues({'handover_seen': streak > 60});
  await _still(tester);
  await _pump(
    tester,
    scale,
    startAt: Routes.today,
    seed: (db) async {
      if (flex) {
        final before = DateTime(now.year, now.month, now.day - 24, 9);
        await withClock(Clock.fixed(before), () async {
          await _seedPlan(db);
          await ProfileRepository(db).setWeekendFlex(on: true);
        });
      }
      await _seedDiary(db, now);
      await logStreak(
        db,
        last: DateTime(now.year, now.month, now.day - 1),
        days: streak - 1,
      );
      if (openWorkout) await _seedOpenWorkout(db, now);
    },
  );
}

/// Last week's workout done to the top of every range, and today's left
/// open after its first sets.
Future<void> _seedOpenWorkout(AppDatabase db, DateTime now) async {
  final profile = (await ProfileRepository(db).profile())!;
  final plan = TrainingPlan(
    place: profile.trainingPlace!,
    days: profile.trainingDays!,
    experience: profile.experience,
  );
  final workout = (plan.dayOf(now.weekday) as TrainingDay).workout;
  List<LoggedSet> sets(PlannedExercise planned, {required bool done}) =>
      List.generate(
        planned.sets,
        (_) => LoggedSet(
          exercise: planned.exercise.id,
          reps: planned.exercise.seconds == null
              ? planned.exercise.reps.$2
              : null,
          seconds: planned.exercise.seconds,
          kg: planned.exercise.weighted ? 40 : null,
          done: done,
        ),
      );
  final repo = WorkoutRepository(db);
  final before = now.subtract(const Duration(days: 7));
  await repo.saveSession(
    day: before,
    workoutKey: workout.key,
    title: workout.title,
    sets: [for (final e in workout.exercises) ...sets(e, done: true)],
    startedAt: before,
    finishedAt: before.add(const Duration(minutes: 48)),
  );
  await repo.saveDraft(
    WorkoutDraft(
      sessionId: WorkoutRepository.newId(),
      workout: workout,
      sets: [
        for (final (i, e) in workout.exercises.indexed) sets(e, done: i == 0),
      ],
      startedAt: now.subtract(const Duration(minutes: 9)),
      updatedAt: now.subtract(const Duration(minutes: 2)),
    ),
  );
}

Finder _field(String label) => find.widgetWithText(TextField, label);

final Finder _search = find.widgetWithText(TextField, 'Search foods');

/// "Search 875 foods", on the Food tab.
Future<void> _openSearch(WidgetTester tester) async {
  await tester.pumpAndSettle();
  final search = find.textContaining(RegExp(r'^Search [\d,]+ foods'));
  // On a short phone it's further down, and not there until it's near.
  for (var i = 0; i < 8 && search.evaluate().isEmpty; i++) {
    await _scroll(tester, -200);
  }
  await tester.ensureVisible(search);
  await tester.pumpAndSettle();
  await tester.tap(search);
  await tester.pumpAndSettle();
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(AuraTabBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

/// The answers a plan is made from, and with them today's first weigh-in.
Future<void> _seedPlan(AppDatabase db) => ProfileRepository(db).saveProfile(
  ProfileAnswers(
    goal: GoalType.loseFat,
    birthDate: DateTime(1996, 5, 10),
    sex: Sex.female,
    heightCm: 160,
    weightKg: 63.9,
    activity: ActivityLevel.lightlyActive,
    diet: DietType.veg,
  ),
);

/// Two weeks of meals this month, three streaks with today in the last one,
/// and twelve weeks of weigh-ins, as someone a fortnight in would have.
Future<void> _seedDiary(AppDatabase db, DateTime now) async {
  await _seedPlan(db);
  final log = LogRepository(db);
  final today = DateTime(now.year, now.month, now.day);
  Future<void> meal(
    DateTime day,
    Meal meal,
    String name,
    double kcal,
    double protein, {
    String unit = 'katori',
    double count = 1,
  }) => log.logEntry(
    NewMealEntry(
      name: name,
      meal: meal,
      day: day,
      portionUnit: unit,
      portionCount: count,
      oilLevel: OilLevel.home,
      grams: 150 * count,
      kcal: kcal,
      proteinG: protein,
      carbsG: kcal * 0.12,
      fatG: kcal * 0.03,
      source: EntrySource.search,
    ),
  );
  for (final d in [2, 3, 5, 6, 9, 10, 12, 16, 17, 19, 20, 23, 24]) {
    final day = DateTime(now.year, now.month, d);
    await meal(day, Meal.breakfast, 'Poha', 270, 6, unit: 'plate');
    await meal(day, Meal.lunch, 'Rajma', 240, 11);
  }
  await meal(today, Meal.breakfast, 'Poha', 270, 6, unit: 'plate');
  await meal(
    today,
    Meal.lunch,
    'Phulka / Plain Roti',
    194,
    7,
    unit: 'piece',
    count: 2,
  );
  await meal(today, Meal.lunch, 'Moong Dal', 160, 10);
  await meal(today, Meal.snack, 'Curd', 98, 5);
  for (final (last, days) in [(12, 4), (20, 5), (25, 3)]) {
    await logStreak(db, last: DateTime(now.year, now.month, last), days: days);
  }
  for (var i = 0; i < 6; i++) {
    await log.addWater(day: today);
  }
  await log.setStepsForDay(day: today, steps: 6400);
  await ProfileRepository(db).saveTraining(
    place: TrainingPlace.gym,
    days: 4,
    experience: Experience.intermediate,
  );
  const kg = [
    66.0,
    65.8,
    65.9,
    65.5,
    65.2,
    65.3,
    64.9,
    64.6,
    64.7,
    64.3,
    64.1,
    63.9,
  ];
  for (var week = 0; week < kg.length; week++) {
    final day = DateTime(today.year, today.month, today.day - 7 * (11 - week));
    await log.saveWeightForDay(day: day, weightKg: kg[week]);
  }
}

Future<void> _tap(WidgetTester tester, String text) async {
  // Rebuild first, so a button enabled by the last change is tappable.
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> _pump(
  WidgetTester tester,
  double textScale, {
  required String startAt,
  Object? startExtra,
  Future<void> Function(AppDatabase db)? seed,
  FakeAccountService? accounts,
  StepCounter? steps,
  FakeSyncRemote? remote,
  LogRepository Function(AppDatabase db)? log,
}) async {
  tester.view
    ..physicalSize = _phone * _sharp
    ..devicePixelRatio = _sharp
    ..viewPadding = FakeViewPadding(top: 30 * _sharp, bottom: 16 * _sharp)
    ..padding = FakeViewPadding(top: 30 * _sharp, bottom: 16 * _sharp);
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  addTearDown(db.close);
  if (seed != null) await tester.runAsync(() => seed(db));
  // What draws Josh and Jeet, loaded for real: in a test's fake time it'd
  // never finish.
  BuddyArt.forget();
  await tester.runAsync(BuddyArt.loadAll);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _app,
      child: ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          // Signing in and syncing with stand-ins, so no network is needed.
          accountServiceProvider.overrideWithValue(
            accounts ?? FakeAccountService(),
          ),
          mealParseRemoteProvider.overrideWithValue(const _Reader()),
          syncRemoteProvider.overrideWithValue(remote ?? FakeSyncRemote()),
          if (steps != null) stepCounterProvider.overrideWithValue(steps),
          if (log != null) logRepositoryProvider.overrideWithValue(log(db)),
        ],
        child: AuraApp(startAt: startAt, startExtra: startExtra),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A phone that counts steps, and has [today] so far.
class _Phone implements StepCounter {
  const _Phone(this.today);

  final int today;

  @override
  Future<StepStatus> status() async =>
      const StepStatus(available: true, allowed: true);

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<int?> stepsBetween(DateTime from, DateTime to) async =>
      from == DateTime(from.year, from.month, from.day) ? today : 0;
}

/// Reads any meal without a network, as the same three dishes: two from the
/// list, and one it has to guess.
class _Reader implements MealParseRemote {
  const _Reader();

  @override
  bool get isConfigured => true;

  @override
  Future<List<RawAiMealItem>> parseText(String text) async => const [
    RawAiMealItem(
      name: 'Roti',
      searchQuery: 'roti',
      quantity: 2,
      unit: 'piece',
      oilLevel: OilLevel.low,
      estimatedGrams: 80,
      kcal: 200,
      proteinG: 7,
      carbsG: 40,
      fatG: 1.6,
      confidence: ParseConfidence.high,
    ),
    RawAiMealItem(
      name: 'Dal',
      searchQuery: 'toor dal tadka',
      quantity: 1,
      unit: 'katori',
      oilLevel: OilLevel.home,
      estimatedGrams: 150,
      kcal: 160,
      proteinG: 9,
      carbsG: 22,
      fatG: 4,
      confidence: ParseConfidence.high,
    ),
    RawAiMealItem(
      name: 'Special curry',
      searchQuery: 'zzz mystery',
      quantity: 1,
      unit: 'bowl',
      oilLevel: OilLevel.home,
      estimatedGrams: 200,
      kcal: 260,
      proteinG: 8,
      carbsG: 20,
      fatG: 15,
      confidence: ParseConfidence.low,
    ),
  ];
}

/// Drags the topmost list by [dy].
Future<void> _scroll(WidgetTester tester, double dy) async {
  await tester.drag(find.byType(Scrollable).hitTestable().first, Offset(0, dy));
  await tester.pumpAndSettle();
}

Future<void> _shot(
  WidgetTester tester,
  String name, {
  bool settle = true,
}) async {
  if (settle) await tester.pumpAndSettle();
  final boundary =
      _app.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(
      pixelRatio: tester.view.devicePixelRatio,
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('$_out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// The app's bundled fonts, plus Roboto and the Material icons as an Android
/// phone has them. Tests draw with a stand-in font otherwise.
Future<void> _loadFonts() async {
  // flutter_tester sits in bin/cache/artifacts/engine/<platform>/.
  final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
  final fonts = '${artifacts.path}/material_fonts';

  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final file in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(file).readAsBytesSync())),
      );
    }
    await loader.load();
  }

  await family('Roboto', [
    for (final weight in ['regular', 'medium', 'bold', 'light'])
      '$fonts/roboto-$weight.ttf',
  ]);
  await family('MaterialIcons', ['$fonts/materialicons-regular.otf']);
  await family('AnekLatin', [
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold'])
      'assets/fonts/AnekLatin-$weight.ttf',
  ]);
  for (final width in ['Wide', 'Tall', 'Small', 'Black']) {
    await family('Anybody$width', ['assets/fonts/Anybody$width.ttf']);
  }
}
