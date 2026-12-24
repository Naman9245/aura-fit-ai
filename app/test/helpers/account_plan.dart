import 'fake_sync_remote.dart';

/// Puts a plan in [remote]'s copy, as another phone made it at [made]: to
/// gain muscle, at a gym four days a week, with changes of their own.
void putAccountPlan(
  FakeSyncRemote remote, {
  required DateTime made,
  Map<String, Object?> profile = const {},
  bool goal = true,
}) {
  final at = made.toUtc().toIso8601String();
  remote.put('profiles', {
    'birth_date': '1996-05-10',
    'sex': 'female',
    'height_cm': 155.0,
    'activity_level': 'active',
    'diet_type': 'vegan',
    'training_place': 'gym',
    'experience': 'intermediate',
    'training_days': 4,
    'routine': accountRoutine,
    'created_at': at,
    'updated_at': at,
    'deleted_at': null,
    ...profile,
  });
  if (!goal) return;
  remote.put('goals', {
    'id': accountGoalId,
    'goal_type': 'gain_muscle',
    'target_weight_kg': null,
    'basis_weight_kg': 64.0,
    'calories_kcal': 2950,
    'protein_g': 128,
    'carbs_g': 409,
    'fat_g': 82,
    'water_ml': 2240,
    'steps': 8000,
    'formula_version': 'v1',
    'weekday_cut_kcal': null,
    'started_at': at,
    'ended_at': null,
    'created_at': at,
    'updated_at': at,
    'deleted_at': null,
  });
}

const accountGoalId = '019a8c3e-6a00-7000-8000-00000000a001';

/// Their own changes to the plan's workouts.
const accountRoutine =
    '{"basis":"gym-4-intermediate",'
    '"workouts":{"legs":[{"id":"back_squat","sets":5}]}}';
