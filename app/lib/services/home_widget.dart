import 'dart:async';

import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the home-screen widget shows: today's targets and what's eaten.
@immutable
class WidgetNumbers {
  const WidgetNumbers({
    required this.day,
    required this.kcalTarget,
    required this.kcalEaten,
    required this.proteinTarget,
    required this.proteinEaten,
    this.who = Who.josh,
  });

  final DateTime day;
  final int kcalTarget;
  final int kcalEaten;
  final int proteinTarget;
  final int proteinEaten;

  /// Who stands beside them.
  final Who who;

  /// The day as the widget compares it with its own: 2026-11-29.
  String get dayKey =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  Map<String, Object> toMap() => {
    'day': dayKey,
    'kcalTarget': kcalTarget,
    'kcalEaten': kcalEaten,
    'proteinTarget': proteinTarget,
    'proteinEaten': proteinEaten,
    'who': who.name,
  };

  @override
  bool operator ==(Object other) =>
      other is WidgetNumbers &&
      other.dayKey == dayKey &&
      other.kcalTarget == kcalTarget &&
      other.kcalEaten == kcalEaten &&
      other.proteinTarget == proteinTarget &&
      other.proteinEaten == proteinEaten &&
      other.who == who;

  @override
  int get hashCode => Object.hash(
    dayKey,
    kcalTarget,
    kcalEaten,
    proteinTarget,
    proteinEaten,
    who,
  );
}

/// A tap on the widget that opened the app.
enum WidgetAction { water, logFood }

/// The home-screen widget (TodayWidget.kt on Android).
abstract class HomeScreenWidget {
  /// Shows [numbers], or asks to open the app when there's no plan.
  Future<void> show(WidgetNumbers? numbers);

  /// The tap that opened the app, once: null after it's been taken.
  Future<WidgetAction?> takeAction();

  /// Fires when a tap arrives while the app is already open.
  Stream<void> get actionWaiting;
}

class PhoneHomeScreenWidget implements HomeScreenWidget {
  PhoneHomeScreenWidget() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'actionWaiting') _waiting.add(null);
    });
  }

  static const _channel = MethodChannel('com.naman9245.aurafit/widget');

  final _waiting = StreamController<void>.broadcast();

  /// What was last sent, so the same numbers aren't sent twice. Unset is
  /// different from null, which is sent once there's no plan.
  Object? _last = const Object();

  @override
  Stream<void> get actionWaiting => _waiting.stream;

  @override
  Future<void> show(WidgetNumbers? numbers) async {
    if (numbers == _last) return;
    _last = numbers;
    try {
      await _channel.invokeMethod<void>('show', numbers?.toMap());
    } on MissingPluginException {
      // Not on Android: there's no widget.
    } catch (error, stack) {
      _last = const Object();
      reportAuraError(error, stack, where: 'home_widget.show');
    }
  }

  @override
  Future<WidgetAction?> takeAction() async {
    try {
      return switch (await _channel.invokeMethod<String>('takeAction')) {
        'water' => WidgetAction.water,
        'log' => WidgetAction.logFood,
        _ => null,
      };
    } on MissingPluginException {
      return null;
    }
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
    unawaited(_waiting.close());
  }
}

final homeScreenWidgetProvider = Provider<HomeScreenWidget>((ref) {
  final widget = PhoneHomeScreenWidget();
  ref.onDispose(widget.dispose);
  return widget;
});

/// Today's diary day, moved on when the app comes back after midnight.
final _todayProvider = NotifierProvider<_Today, DateTime>(_Today.new);

class _Today extends Notifier<DateTime> {
  @override
  DateTime build() {
    final listener = AppLifecycleListener(
      onResume: () {
        final now = diaryDay(clock.now());
        if (now != state) state = now;
      },
    );
    ref.onDispose(listener.dispose);
    return diaryDay(clock.now());
  }
}

/// Keeps the home-screen widget showing today's numbers, for as long as
/// the app runs.
final homeWidgetSyncProvider = Provider<void>((ref) {
  final widget = ref.watch(homeScreenWidgetProvider);
  final day = ref.watch(_todayProvider);
  final plan = ref.watch(explainedGoalProvider);
  final summary = ref.watch(daySummaryProvider(day));
  switch ((plan, summary)) {
    case (AsyncData(value: null), _):
      unawaited(widget.show(null));
    case (AsyncData(value: final plan?), AsyncData(value: final summary)):
      unawaited(
        widget.show(
          WidgetNumbers(
            day: day,
            kcalTarget: plan.goal.caloriesKcal,
            kcalEaten: summary.totalKcal.round(),
            proteinTarget: plan.goal.proteinG,
            proteinEaten: summary.totalProteinG.round(),
            who: ref.watch(whoProvider),
          ),
        ),
      );
    default:
      // Still loading, or couldn't load: the widget keeps what it has.
      break;
  }
});
