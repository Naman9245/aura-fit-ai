import 'package:aurafit/services/coach_rules.dart';
import 'package:aurafit/widgets/josh.dart';

// Josh's streak until workouts arrive: a day counts once a meal is logged
// on it. Missing a day only pauses the streak. It never resets, and Josh
// never shrinks.

/// The days logged up to and including [today].
int streakDays(Set<DateTime> loggedDays, DateTime today) =>
    loggedDays.where((day) => !day.isAfter(today)).length;

/// The streak Josh reaches his next look at, or null in beast mode.
int? nextStageAt(int days) {
  final now = JoshGrowth.forStreak(days);
  return now == JoshGrowth.day90
      ? null
      : JoshGrowth.values[now.index + 1].fromDay;
}

/// The streak's headline, like "24-DAY STREAK".
String streakTitle(int days) => days == 0 ? 'DAY 1' : '$days-DAY STREAK';

/// What Josh says about his streak, and how far his next stage is.
String streakLine(int days) {
  final next = nextStageAt(days);
  final left = next == null ? 0 : next - days;
  final more = left == 1 ? '1 more day' : '$left more days';
  return switch (JoshGrowth.forStreak(days)) {
    _ when days == 0 =>
      'Log a meal and Josh starts growing. He gets fitter every week you '
          'keep at it.',
    JoshGrowth.day1 =>
      'Josh is a cub. $more logged and he picks up his first dumbbell.',
    JoshGrowth.day5 => 'Josh is lifting. $more and his arms get stronger.',
    JoshGrowth.day15 => 'Josh is getting strong. $more and he\'s fit.',
    JoshGrowth.day30 => 'Josh is fit. $more and his abs show.',
    JoshGrowth.day45 =>
      'Josh is strong, abs and all. $more and he\'s stronger still.',
    JoshGrowth.day60 => 'Josh is nearly there. $more to beast mode.',
    JoshGrowth.day90 =>
      'Beast mode. Josh can\'t get any stronger, and he\'ll keep showing up '
          'with you.',
  };
}

/// Josh's mood on Today: never sad or cross, whatever the numbers say.
JoshMood todayMood({
  required CalmFeedback feedback,
  required bool isToday,
  required int hour,
  required int mealCount,
  required double proteinEatenG,
  required int proteinTargetG,
}) {
  if (!isToday || feedback.isAmber) return JoshMood.calm;
  if (hour >= 22) return JoshMood.sleepy;
  if (proteinTargetG > 0 && proteinEatenG.round() >= proteinTargetG) {
    return JoshMood.proud;
  }
  if (mealCount == 0) return JoshMood.happy;
  return JoshMood.fired;
}

/// Josh's hello on Today, by the time of day.
String todayGreeting({required bool isToday, required int hour}) {
  if (!isToday) return 'YESTERDAY';
  if (hour < 12) return 'GOOD MORNING';
  if (hour < 17) return 'GOOD AFTERNOON';
  return 'GOOD EVENING';
}
