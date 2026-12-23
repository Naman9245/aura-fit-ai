import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The streak Josh stays until: then he goes on a break, and Jeet takes
/// over.
const jeetFromDay = 60;

/// The marks on the road to day 60, and on the new one from there.
const joshRoad = [5, 10, 21, 30, jeetFromDay];
const jeetRoad = [75, 90, 120, 180, 365];

/// Today's streak.
final streakProvider = Provider<int>(
  (ref) => streakDays(
    ref.watch(loggedDaysProvider).value ?? const {},
    diaryDay(clock.now()),
  ),
);

/// Who's in the app: Josh until the streak reaches [jeetFromDay], then
/// Jeet. A missed day only pauses the streak, so once Jeet is here he stays.
final whoProvider = Provider<Who>((ref) {
  final days = ref.watch(streakProvider);
  if (days < jeetFromDay) return Who.josh;
  // On the day itself Josh is still here until he's said goodbye.
  return ref.watch(handoverProvider) == Handover.waiting ? Who.josh : Who.jeet;
});

/// Whether Josh has handed over to Jeet on this phone.
enum Handover {
  /// Not read from the phone yet.
  unknown,

  /// The goodbye hasn't been shown.
  waiting,
  done,
}

/// Whether the streak has reached day 60 and Josh hasn't said goodbye yet.
final handoverDueProvider = Provider<bool>(
  (ref) =>
      ref.watch(streakProvider) >= jeetFromDay &&
      ref.watch(handoverProvider) == Handover.waiting,
);

/// Remembers that the day-60 goodbye was shown, so it plays once.
final handoverProvider = NotifierProvider<HandoverSeen, Handover>(
  HandoverSeen.new,
);

class HandoverSeen extends Notifier<Handover> {
  static const _key = 'handover_seen';

  @override
  Handover build() {
    _read();
    return Handover.unknown;
  }

  Future<void> _read() async {
    var seen = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      seen = prefs.getBool(_key) ?? false;
    } on Object {
      // Unreadable: showing the goodbye again does no harm.
    }
    if (ref.mounted && state == Handover.unknown) {
      state = seen ? Handover.done : Handover.waiting;
    }
  }

  Future<void> finish() async {
    state = Handover.done;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, true);
    } on Object {
      // It'll play once more next time, which is fine.
    }
  }
}

/// The streak you said you're going for, kept on this phone.
final streakGoalProvider = NotifierProvider<StreakGoal, int>(StreakGoal.new);

class StreakGoal extends Notifier<int> {
  static const _key = 'streak_goal';

  /// The choices, as on the setup's tiles.
  static const choices = [5, 10, 21, 30, 60];
  static const usual = 30;

  @override
  int build() {
    _read();
    return usual;
  }

  Future<void> _read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final kept = prefs.getInt(_key);
      if (kept != null && ref.mounted) state = kept;
    } on Object {
      // The usual goal does.
    }
  }

  Future<void> set(int days) async {
    state = days;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_key, days);
    } on Object {
      // Kept until the app closes, at least.
    }
  }
}

/// The days logged up to and including [today]. A day counts once a meal or
/// a workout is logged on it. Missing a day only pauses the streak: it never
/// starts again from nothing.
int streakDays(Set<DateTime> loggedDays, DateTime today) =>
    loggedDays.where((day) => !day.isAfter(today)).length;
