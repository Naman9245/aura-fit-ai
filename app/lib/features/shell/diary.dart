import 'dart:async';

import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/nutrition/log_meal_screen.dart';
import 'package:aurafit/services/today.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Whether Today and Food show yesterday. One switch for both tabs, so a
/// meal logged on Food lands on the day Today shows.
final viewingYesterdayProvider = NotifierProvider<ViewingYesterday, bool>(
  ViewingYesterday.new,
);

class ViewingYesterday extends Notifier<bool> {
  @override
  bool build() {
    // A new day opens on Today.
    ref.watch(todayProvider);
    return false;
  }

  void show({required bool yesterday}) => state = yesterday;
}

/// The diary day on show: today, or yesterday.
final viewedDayProvider = Provider<DateTime>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(viewingYesterdayProvider)
      ? DateTime(today.year, today.month, today.day - 1)
      : today;
});

/// Yesterday or Today, for Today and Food together.
class DaySwitch extends ConsumerWidget {
  const DaySwitch({super.key, required this.isToday});

  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    // Yesterday is read as soon as today is in, ready for the tap. Until a
    // day has been read it looks empty, so every number would set off for
    // that first and then turn round.
    if (ref.watch(daySummaryProvider(today)).hasValue) {
      final yesterday = DateTime(today.year, today.month, today.day - 1);
      ref
        ..watch(daySummaryProvider(yesterday))
        ..watch(sevenDayAverageProvider(yesterday))
        ..watch(weekWorkoutsProvider(yesterday));
    }
    return AuraSeg<bool>(
      options: const {true: 'Yesterday', false: 'Today'},
      selected: !isToday,
      onSelect: (yesterday) {
        HapticFeedback.selectionClick().ignore();
        ref.read(viewingYesterdayProvider.notifier).show(yesterday: yesterday);
      },
    );
  }
}

/// Says what was just done, with a one-tap Undo (PRD N11).
void showUndo(BuildContext context, UndoAction action) =>
    showUndoOn(ScaffoldMessenger.of(context), action);

/// [showUndo] for something that takes a moment: got before it starts, it
/// still works once what was tapped has left the screen.
ValueChanged<UndoAction> undoBar(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  return (action) => showUndoOn(messenger, action);
}

/// [showUndo] on [messenger], for when the screen that did it has closed.
void showUndoOn(ScaffoldMessengerState messenger, UndoAction action) {
  // It's saved, but the app was closed meanwhile: nowhere left to say so.
  if (!messenger.mounted) return;
  // A small tap in the hand for every log, as well as the bar.
  HapticFeedback.lightImpact().ignore();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(action.message),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => unawaited(action.undo()),
        ),
      ),
    );
}

/// Opens the meal logger, and offers Undo for whatever it saved. True when
/// something was saved.
Future<bool> openMealLogger(BuildContext context, LogMealArgs args) async {
  final messenger = ScaffoldMessenger.of(context);
  final result = await context.push<UndoAction>(Routes.logMeal, extra: args);
  if (result == null) return false;
  // Whoever's on the tab eats what was logged, once the page has closed.
  StageHand.feedWhenBack();
  showUndoOn(messenger, result);
  return true;
}
