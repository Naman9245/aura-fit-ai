import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/services/streak.dart';
import 'package:aurafit/services/today.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The streak Josh stays until: then he goes on a break, and Jeet takes
/// over.
const jeetFromDay = 60;

/// The marks on the road to day 60, and on the one that goes on from there.
const firstRoad = [5, 10, 21, 30, jeetFromDay];
const onwardRoad = [75, 90, 120, 180, 365];

/// Today's streak: the days in a row with water, steps and weight logged.
/// A day without all three starts it again.
final streakProvider = Provider<int>(
  (ref) => (ref.watch(streakDiaryProvider).value ?? StreakDiary.empty).upTo(
    ref.watch(todayProvider),
  ),
);

/// Whether today is in the streak already. Null until it's known.
final todayCountsProvider = Provider<bool?>(
  (ref) =>
      ref.watch(streakDiaryProvider).value?.counts(ref.watch(todayProvider)),
);

/// The longest streak so far.
final bestStreakProvider = Provider<int>(
  (ref) => (ref.watch(streakDiaryProvider).value ?? StreakDiary.empty).best(
    ref.watch(todayProvider),
  ),
);

/// Who's in the app: Josh until a streak has reached [jeetFromDay], then
/// Jeet. He stays, however the streak goes after that.
final whoProvider = Provider<Who>((ref) {
  final best = ref.watch(bestStreakProvider);
  return switch (ref.watch(handoverProvider)) {
    // On the day itself Josh is still here until he's said goodbye.
    Handover.waiting => Who.josh,
    Handover.unknown => best >= jeetFromDay ? Who.jeet : Who.josh,
    // And once he has, a glass of water taken back that day doesn't fetch
    // him again.
    Handover.done => best >= jeetFromDay - 1 ? Who.jeet : Who.josh,
  };
});

/// Whether Josh has handed over to Jeet on this phone.
enum Handover {
  /// Not read from the phone yet.
  unknown,

  /// The goodbye hasn't been shown.
  waiting,
  done,
}

/// Whether a streak has reached day 60 and Josh hasn't said goodbye yet.
final handoverDueProvider = Provider<bool>(
  (ref) =>
      ref.watch(bestStreakProvider) >= jeetFromDay &&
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
