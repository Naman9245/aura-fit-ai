import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/workouts.dart';

/// Someone who trains at a gym, with Monday's workout left open since [at]
/// after its first set.
Future<void> leaveWorkoutOpen(AppDatabase db, DateTime at) async {
  await ProfileRepository(db).saveTraining(
    place: TrainingPlace.gym,
    days: 6,
    experience: Experience.beginner,
  );
  const plan = TrainingPlan(
    place: TrainingPlace.gym,
    days: 6,
    experience: Experience.beginner,
  );
  final workout = (plan.dayOf(DateTime.monday) as TrainingDay).workout;
  await WorkoutRepository(db).saveDraft(
    WorkoutDraft(
      sessionId: WorkoutRepository.newId(),
      workout: workout,
      sets: [
        for (final (i, planned) in workout.exercises.indexed)
          List.generate(
            planned.sets,
            (n) => LoggedSet(
              exercise: planned.exercise.id,
              reps: planned.exercise.seconds == null ? 10 : null,
              seconds: planned.exercise.seconds,
              kg: planned.exercise.weighted ? 20 : null,
              done: i == 0 && n == 0,
            ),
          ),
      ],
      startedAt: at.subtract(const Duration(minutes: 10)),
      updatedAt: at,
    ),
  );
}
