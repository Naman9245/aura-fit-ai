import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';

/// Water, steps and weight on each of the [days] days up to [last]: a
/// streak that long.
Future<void> logStreak(
  AppDatabase db, {
  required DateTime last,
  required int days,
}) async {
  final log = LogRepository(db);
  for (var i = 0; i < days; i++) {
    final day = DateTime(last.year, last.month, last.day - i);
    await log.addWater(day: day, ml: 500);
    await log.setStepsForDay(day: day, steps: 8000);
    await log.saveWeightForDay(day: day, weightKg: 64 + (i % 5) / 10);
  }
}
