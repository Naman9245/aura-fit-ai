import 'dart:io';

import 'package:aurafit/data/sync/sync_engine.dart';
import 'package:aurafit/features/account/account_sheet.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:flutter_test/flutter_test.dart';

// What people read about their data has to keep up with what the app sends.
// Workouts once went to the account for a month before any of it said so.
//
// Something new to sync fails here. Before adding it below, say it in plain
// words in all of these: the privacy policy and the deletion page on the
// website, the consent box (`consentText`), the deletion warning
// (`deletionText`) and `docs/data-map.md`, which also has the answers for
// Google Play's Data safety form.

/// What each table that goes to the account is called, wherever people agree
/// to it or delete it.
const _calls = {
  'profiles': ['profile', 'training plan'],
  'goals': ['targets'],
  'weight_logs': ['weigh-ins'],
  'meal_entries': ['food'],
  'saved_meals': ['food'],
  'saved_meal_items': ['food'],
  'health_samples': ['water', 'steps'],
  'workout_sessions': ['workouts'],
};

/// The privacy policy's words for every column of them.
const _says = {
  'birth date': ['profiles.birth_date'],
  'sex': ['profiles.sex'],
  'height': ['profiles.height_cm'],
  'activity level': ['profiles.activity_level'],
  'diet type': ['profiles.diet_type'],
  'where you train': ['profiles.training_place'],
  'how experienced you are': ['profiles.experience'],
  'how many days a week': ['profiles.training_days'],
  'changes you make to your plan': ['profiles.routine'],
  'your goal': ['goals.goal_type', 'goals.formula_version'],
  'weight you started from': ['goals.basis_weight_kg'],
  'weight you want': ['goals.target_weight_kg'],
  'calories, protein, carbs, fat, water and steps to aim for': [
    'goals.calories_kcal',
    'goals.protein_g',
    'goals.carbs_g',
    'goals.fat_g',
    'goals.water_ml',
    'goals.steps',
    'goals.weekday_cut_kcal',
  ],
  'when they changed': ['goals.started_at', 'goals.ended_at'],
  'weights you enter': ['weight_logs.day', 'weight_logs.weight_kg'],
  'dish': [
    'meal_entries.food_id',
    'meal_entries.name',
    'meal_entries.source',
    'saved_meal_items.food_id',
    'saved_meal_items.name',
  ],
  'portion': [
    'meal_entries.portion_unit',
    'meal_entries.portion_count',
    'meal_entries.grams',
    'saved_meal_items.portion_unit',
    'saved_meal_items.portion_count',
    'saved_meal_items.grams',
  ],
  'oil level': ['meal_entries.oil_level', 'saved_meal_items.oil_level'],
  'calories and macros': [
    'meal_entries.kcal',
    'meal_entries.protein_g',
    'meal_entries.carbs_g',
    'meal_entries.fat_g',
    'saved_meal_items.kcal',
    'saved_meal_items.protein_g',
    'saved_meal_items.carbs_g',
    'saved_meal_items.fat_g',
  ],
  'when you ate it': [
    'meal_entries.meal',
    'meal_entries.day',
    'meal_entries.eaten_at',
  ],
  'meals you save': [
    'saved_meals.name',
    'saved_meal_items.saved_meal_id',
    'saved_meal_items.sort_order',
  ],
  'water you drink and the steps you take': [
    'health_samples.metric',
    'health_samples.day',
    'health_samples.value',
  ],
  'your phone’s own count': [
    'health_samples.source',
    'health_samples.started_at',
    'health_samples.measured_at',
  ],
  'workout you finish': [
    'workout_sessions.workout_key',
    'workout_sessions.title',
  ],
  'exercises, sets, reps and weights': [
    'workout_sessions.sets',
    'workout_sessions.sets_done',
    'workout_sessions.sets_planned',
  ],
  'when you did it and how long it took': [
    'workout_sessions.day',
    'workout_sessions.duration_min',
    'workout_sessions.started_at',
    'workout_sessions.finished_at',
  ],
};

/// Which row it is and when it changed, in every table. The policy says
/// what becomes of a row that's deleted.
const _bookkeeping = {'id', 'created_at', 'updated_at', 'deleted_at'};

/// A page of the website as it reads: on one line, without the tags in its
/// text.
String _page(String name) =>
    File('../frontend/src/app/(marketing)/$name/page.tsx')
        .readAsStringSync()
        .replaceAll('{" "}', ' ')
        .replaceAll(RegExp(r'</?(p|ul|ol|li|h2|strong|a|Link)\b[^>]*>'), ' ')
        .replaceAll('&apos;', '’')
        .replaceAll(RegExp(r'\s+'), ' ');

void main() {
  final policy = _page('privacy');

  test('everything that goes to the account has a name people know', () {
    expect(SyncEngine.sent.keys, unorderedEquals(_calls.keys));
    final map = File('../docs/data-map.md').readAsStringSync();
    for (final MapEntry(key: table, value: words) in _calls.entries) {
      expect(map, contains('`$table`'), reason: 'docs/data-map.md');
      for (final word in words) {
        expect(consentText, contains(word), reason: 'the consent box');
        expect(policy, contains(word), reason: 'the privacy policy');
        expect(
          _page('delete-account'),
          contains(word),
          reason: 'the deletion page',
        );
        // It says "meals", as the app does.
        expect(
          deletionText.replaceAll('meals', 'food'),
          contains(word),
          reason: 'the deletion warning',
        );
      }
    }
  });

  test('the privacy policy has words for every column that’s sent', () {
    final sent = {
      for (final MapEntry(key: table, value: columns)
          in SyncEngine.sent.entries)
        for (final column in columns)
          if (!_bookkeeping.contains(column)) '$table.$column',
    };
    final said = [for (final columns in _says.values) ...columns];
    expect(said, unorderedEquals(sent));
    for (final words in _says.keys) {
      expect(policy, contains(words));
    }
  });

  test('the privacy policy says who hears a spoken meal, apart from who '
      'reads it', () {
    expect(policy, contains('your phone’s own speech app'));
    expect(policy, contains('never gets the sound'));
    expect(policy, contains('Google Gemini reads a meal'));
  });

  // The Gemini key is on the free service. Once it's on the paid one, these
  // change together: docs/data-map.md says how.
  test('everyone who agrees knows what Google may do with a meal’s words', () {
    expect(policy, contains('Gemini’s free service'));
    for (final (where, text) in [
      ('the privacy policy', policy),
      ('the consent box', consentText),
      ('docs/data-map.md', File('../docs/data-map.md').readAsStringSync()),
    ]) {
      expect(text, contains('improve its products'), reason: where);
    }
    expect(_page('delete-account'), contains('Google may, but it isn’t told'));
  });
}
