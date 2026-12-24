import 'dart:async';

import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the phone can count steps, and whether it's allowed to.
@immutable
class StepStatus {
  const StepStatus({required this.available, required this.allowed});

  static const none = StepStatus(available: false, allowed: false);

  /// The phone has a step sensor.
  final bool available;

  /// The person allowed "Physical activity".
  final bool allowed;

  bool get counting => available && allowed;
}

/// The phone's own step sensor (StepCounter.kt on Android).
abstract class StepCounter {
  Future<StepStatus> status();

  /// Asks to use it. True once allowed.
  Future<bool> requestPermission();

  /// Starts the readings every 15 minutes, even with the app closed.
  Future<void> start();

  /// Stops them, and forgets the ones it has: the plan they were for is
  /// coming off the phone.
  Future<void> stop();

  /// Steps between [from] and [to], or null if the sensor didn't answer.
  Future<int?> stepsBetween(DateTime from, DateTime to);
}

class PhoneStepCounter implements StepCounter {
  const PhoneStepCounter();

  static const _channel = MethodChannel('com.naman9245.aurafit/steps');

  @override
  Future<StepStatus> status() async {
    try {
      final status = await _channel.invokeMapMethod<String, Object?>('status');
      return StepStatus(
        available: status?['available'] == true,
        allowed: status?['allowed'] == true,
      );
    } on MissingPluginException {
      // Not on Android: there's nothing to count with.
      return StepStatus.none;
    }
  }

  @override
  Future<bool> requestPermission() async =>
      await _channel.invokeMethod<bool>('requestPermission') ?? false;

  @override
  Future<void> start() => _channel.invokeMethod<bool>('start');

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on MissingPluginException {
      // Not on Android: nothing was counting.
    }
  }

  @override
  Future<int?> stepsBetween(DateTime from, DateTime to) async {
    final steps = await _channel.invokeMethod<int>('stepsBetween', {
      'start': from.millisecondsSinceEpoch,
      'end': to.millisecondsSinceEpoch,
    });
    return steps;
  }
}

final stepCounterProvider = Provider<StepCounter>(
  (ref) => const PhoneStepCounter(),
);

/// Whether steps are counted by the phone, checked again after asking.
final stepStatusProvider = FutureProvider<StepStatus>(
  (ref) => ref.watch(stepCounterProvider).status(),
);

/// Brings today's and yesterday's phone-counted steps into the diary. It
/// only adds to steps typed in by hand, and leaves alone a day they were
/// taken off. Does nothing until allowed, or with no plan on the phone.
Future<void> syncPhoneSteps(Ref ref) async {
  try {
    // Read now: the tabs can close while the sensor answers, and ref with
    // them.
    final counter = ref.read(stepCounterProvider);
    final log = ref.read(logRepositoryProvider);
    if (!await log.startPhoneSteps()) return;
    final status = await counter.status();
    if (!status.counting) return;
    await counter.start();
    final now = clock.now();
    final today = diaryDay(now);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    // Yesterday's count is final once today starts; then today's so far.
    for (final (day, end) in [(yesterday, today), (today, now)]) {
      final from = await log.phoneStepsFrom(day);
      if (from == null || !from.isBefore(end)) continue;
      final steps = await counter.stepsBetween(from, end);
      if (steps == null) continue;
      await log.savePhoneSteps(day: day, from: from, steps: steps);
    }
  } catch (error, stack) {
    reportAuraError(error, stack, where: 'steps.sync');
  }
}

/// Stops the phone's readings as a plan comes off it, without waiting: what
/// keeps them from the next person is [LogRepository.startPhoneSteps], and
/// signing out mustn't hang on a sensor.
void stopPhoneSteps(StepCounter counter) => unawaited(
  counter.stop().catchError(
    (Object error, StackTrace stack) =>
        reportAuraError(error, stack, where: 'steps.stop'),
  ),
);

/// Keeps the phone's steps coming in: when the app opens, whenever it comes
/// back to the front, and every few minutes while it's open, so a walk
/// shows up without leaving the app. Only while the tabs are open: signing
/// out ends it, and the next person's tabs start it afresh.
final phoneStepsProvider = Provider.autoDispose<void>((ref) {
  Timer? timer;
  void keepChecking() {
    timer?.cancel();
    timer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => syncPhoneSteps(ref).ignore(),
    );
  }

  syncPhoneSteps(ref).ignore();
  keepChecking();
  final listener = AppLifecycleListener(
    onResume: () {
      syncPhoneSteps(ref).ignore();
      keepChecking();
    },
    onPause: () => timer?.cancel(),
  );
  ref.onDispose(() {
    timer?.cancel();
    listener.dispose();
  });
});
