import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/data/account_data.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:aurafit/services/workouts.dart';
import 'package:aurafit/services/meal_text_parser.dart';
import 'package:aurafit/services/streak.dart';
import 'package:aurafit/services/today.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The phone's database. Tests override it with an in-memory one.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});

/// The "Send crash reports" switch. Tests override it with a fake.
final crashReportsProvider = Provider<CrashReportSwitch>((ref) => crashReports);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(appDatabaseProvider)),
);

final foodRepositoryProvider = Provider<FoodRepository>(
  (ref) => FoodRepository(ref.watch(appDatabaseProvider)),
);

final logRepositoryProvider = Provider<LogRepository>(
  (ref) => LogRepository(ref.watch(appDatabaseProvider)),
);

final mealParseRemoteProvider = Provider<MealParseRemote>(
  (ref) => SupabaseMealParseRemote(),
);

final mealTextParserProvider = Provider<MealTextParser>(
  (ref) => MealTextParser(
    ref.watch(foodRepositoryProvider),
    ref.watch(mealParseRemoteProvider),
  ),
);

final accountDataProvider = Provider<AccountData>(
  (ref) => AccountData(ref.watch(appDatabaseProvider)),
);

/// The account this phone's data belongs to, once it has synced; it stays
/// known while signed out, until signing out takes the data off the phone.
final phoneOwnerProvider = StreamProvider<SyncAccountRow?>(
  (ref) => ref.watch(accountDataProvider).watchOwner(),
);

/// Whether the account was asked to be deleted, and nobody knows yet if it
/// was.
final deletionAskedProvider = StreamProvider<bool>(
  (ref) => ref.watch(accountDataProvider).watchDeletionAsked(),
);

/// Whether the account's plan is on this phone yet.
final accountPlanProvider = StreamProvider<AccountPlan>(
  (ref) => ref.watch(accountDataProvider).watchPlan(),
);

/// The active profile row, kept up to date.
final profileProvider = StreamProvider<ProfileRow?>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(
    db.profiles,
  )..where((p) => p.deletedAt.isNull())).watchSingleOrNull();
});

/// The active goal with the working behind it, kept up to date.
final explainedGoalProvider = StreamProvider<ExplainedGoal?>(
  (ref) => ref.watch(profileRepositoryProvider).watchExplainedGoal(),
);

/// The targets of every day, or null without a plan.
final targetHistoryProvider = Provider<TargetHistory?>((ref) {
  final all = ref.watch(explainedGoalProvider).value?.all;
  final today = ref.watch(todayProvider);
  return all == null ? null : TargetHistory(all, today: today);
});

/// The targets of a diary [DateTime]: its own goal's, with weekend flex.
/// Whatever shows a day's target takes it from here.
final dayTargetsProvider = Provider.family<DayTargets?, DateTime>(
  (ref, day) => ref.watch(targetHistoryProvider)?.on(day),
);

/// What the body uses on a diary [DateTime], from the working behind that
/// day's goal, when it's known.
final maintenanceProvider = Provider.family<double?, DateTime>((ref, day) {
  final plan = ref.watch(explainedGoalProvider).value;
  final goal = ref.watch(dayTargetsProvider(day))?.goal;
  if (plan == null || goal == null) return null;
  if (goal.id == plan.goal.id) return plan.targets?.maintenanceKcal;
  final profile = ref.watch(profileProvider).value;
  if (profile == null) return null;
  return ref
      .watch(profileRepositoryProvider)
      .explainPast(profile, goal, plan.all)
      ?.maintenanceKcal;
});

/// Live summary of meals, water, steps and weigh-in for a diary [DateTime].
final daySummaryProvider = StreamProvider.family<DaySummary, DateTime>(
  (ref, day) => ref.watch(logRepositoryProvider).watchDay(day),
);

/// Live 7-day rolling calorie and protein average ending on [DateTime].
final sevenDayAverageProvider =
    StreamProvider.family<SevenDayAverage, DateTime>(
      (ref, endDay) =>
          ref.watch(logRepositoryProvider).watchSevenDayAverage(endDay),
    );

/// Live saved meals / favourites.
final savedMealsProvider = StreamProvider<List<SavedMealBundle>>(
  (ref) => ref.watch(logRepositoryProvider).watchSavedMeals(),
);

/// Every day with a meal logged.
final mealDaysProvider = StreamProvider<Set<DateTime>>(
  (ref) => ref.watch(logRepositoryProvider).watchLoggedDays(),
);

/// Every day with a meal or a workout logged, for the Progress calendar.
/// Known once both are: a day with only one of them would look empty.
final loggedDaysProvider = Provider<AsyncValue<Set<DateTime>>>((ref) {
  final meals = ref.watch(mealDaysProvider);
  final workouts = ref.watch(workoutDaysProvider);
  if ((meals.value, workouts.value) case (final meals?, final workouts?)) {
    return AsyncData({...meals, ...workouts});
  }
  for (final read in [meals, workouts]) {
    if (read case AsyncValue(hasValue: false, :final error?)) {
      return AsyncError(error, read.stackTrace ?? StackTrace.empty);
    }
  }
  return const AsyncLoading();
});

/// What every day has of what the streak needs: water, steps and weight.
final streakDiaryProvider = StreamProvider<StreakDiary>(
  (ref) => ref.watch(logRepositoryProvider).watchStreakDiary(),
);

/// How far back the weight trend looks: 12 weeks.
const weightTrendDays = 84;

/// Weigh-ins over the last [weightTrendDays], oldest first (PRD D3).
final weighInsProvider = StreamProvider<List<WeightLogRow>>((ref) {
  final today = ref.watch(todayProvider);
  final from = DateTime(
    today.year,
    today.month,
    today.day - weightTrendDays + 1,
  );
  return ref.watch(logRepositoryProvider).watchWeighIns(from: from);
});

final workoutRepositoryProvider = Provider<WorkoutRepository>(
  (ref) => WorkoutRepository(ref.watch(appDatabaseProvider)),
);

/// The workout under way or left unfinished, if there is one.
final workoutDraftProvider = StreamProvider<WorkoutDraft?>(
  (ref) => ref.watch(workoutRepositoryProvider).watchDraft(),
);

/// This week's training plan, or null until where and how often to train
/// are chosen.
final trainingPlanProvider = Provider<TrainingPlan?>((ref) {
  final profile = ref.watch(profileProvider).value;
  final place = profile?.trainingPlace;
  if (place == null) return null;
  return TrainingPlan(
    place: place,
    days: profile?.trainingDays ?? suggestedDays(profile?.experience),
    experience: profile?.experience,
    routine: Routine.fromJson(profile?.routine),
  );
});

/// Workouts done in the week (Monday to Sunday) that holds a day.
final weekWorkoutsProvider =
    StreamProvider.family<List<WorkoutSessionRow>, DateTime>((ref, day) {
      final d = diaryDay(day);
      final monday = DateTime(d.year, d.month, d.day - (d.weekday - 1));
      final sunday = DateTime(monday.year, monday.month, monday.day + 6);
      return ref.watch(workoutRepositoryProvider).watchBetween(monday, sunday);
    });

/// Every day with a workout, for the calendar and the goals.
final workoutDaysProvider = StreamProvider<Set<DateTime>>(
  (ref) => ref.watch(workoutRepositoryProvider).watchWorkoutDays(),
);

/// How many meals, weigh-ins and workouts this phone holds: for someone
/// who never signed in, how much is kept only here.
final localLogCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db
      .customSelect(
        'SELECT '
        '(SELECT COUNT(*) FROM meal_entries WHERE deleted_at IS NULL) + '
        '(SELECT COUNT(*) FROM weight_logs WHERE deleted_at IS NULL) + '
        '(SELECT COUNT(*) FROM workout_sessions WHERE deleted_at IS NULL) '
        'AS n',
        readsFrom: {db.mealEntries, db.weightLogs, db.workoutSessions},
      )
      .watchSingle()
      .map((row) => row.read<int>('n'));
});

/// Every food in the catalogue, by id.
final foodsByIdProvider = FutureProvider<Map<String, FoodItem>>((ref) async {
  final foods = await ref.watch(foodRepositoryProvider).allFoods();
  return {for (final food in foods) food.id: food};
});

/// How each food was last logged, by food id.
final lastPortionsProvider = StreamProvider<Map<String, LastPortion>>(
  (ref) => ref.watch(logRepositoryProvider).watchLastPortions(),
);

/// The foods most often logged at a meal lately, by food id.
final usualFoodsProvider = StreamProvider.family<List<String>, Meal>(
  (ref, meal) => ref.watch(logRepositoryProvider).watchUsualFoods(meal),
);

/// Recent distinct dishes for thumb-reach re-logging.
final recentFoodsProvider = StreamProvider<List<MealEntryRow>>(
  (ref) => ref.watch(logRepositoryProvider).watchRecentFoods(),
);
