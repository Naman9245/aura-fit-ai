import 'dart:math' as math;

import 'package:aurafit/core/format.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/targets.dart';
import 'package:flutter/foundation.dart';

/// Tone for dashboard feedback. Never red and never celebratory for eating
/// below the safe floor (PRD D4, Experience rules).
enum CalmTone { neutral, amber }

@immutable
class CalmFeedback {
  const CalmFeedback({required this.tone, required this.message});

  final CalmTone tone;
  final String message;

  bool get isAmber => tone == CalmTone.amber;
}

/// Evaluates today's (or yesterday's) intake against the person's target,
/// maintenance energy and safe floor, without red alarms or guilt (PRD D4).
CalmFeedback evaluateDayFeedback({
  required double eatenKcal,
  required int targetKcal,
  required double? maintenanceKcal,
  required Sex? sex,
  required bool isToday,
  required int currentHour,
  required int mealCount,
}) {
  final eaten = eatenKcal.round();
  final floor = calorieFloorKcal(sex);

  // Over target: calm amber with how the day compares to maintenance. Never red.
  if (eaten > targetKcal) {
    final over = eaten - targetKcal;
    if (maintenanceKcal != null) {
      final maint = maintenanceKcal.round();
      if (eaten <= maint) {
        return CalmFeedback(
          tone: CalmTone.amber,
          message:
              '${formatWhole(over)} kcal over target, still below what your '
              'body uses (${formatWhole(maint)} kcal). One day doesn\'t '
              'change the week.',
        );
      }
      final overMaint = eaten - maint;
      return CalmFeedback(
        tone: CalmTone.amber,
        message:
            '${formatWhole(over)} kcal over target (${formatWhole(overMaint)} '
            'kcal above maintenance). One day doesn\'t change the week — '
            'check your 7-day average.',
      );
    }
    return CalmFeedback(
      tone: CalmTone.amber,
      message:
          '${formatWhole(over)} kcal over target. One day doesn\'t change the '
          'week — check your 7-day average.',
    );
  }

  // Evening or completed yesterday far under target / below safe floor:
  // ask calmly whether a meal is missing; never praise undereating.
  final checkUnderEating =
      (isToday && currentHour >= 19) || (!isToday && mealCount > 0);
  if (checkUnderEating &&
      (eaten < floor || eaten < (targetKcal * 0.65).round())) {
    if (mealCount == 0) {
      return const CalmFeedback(
        tone: CalmTone.amber,
        message:
            'Nothing is logged yet for this evening — is a meal still to be '
            'added?',
      );
    }
    return CalmFeedback(
      tone: CalmTone.amber,
      message:
          'Looks low so far (${formatWhole(eaten)} kcal) — is a meal missing? '
          'Staying at or above ${formatWhole(floor)} kcal keeps your plan safe.',
    );
  }

  if (mealCount == 0) {
    return CalmFeedback(
      tone: CalmTone.neutral,
      message:
          'Target: ${formatWhole(targetKcal)} kcal. Log a meal by search, '
          'text or repeat below.',
    );
  }

  final left = math.max(0, targetKcal - eaten);
  if (left <= 40) {
    return CalmFeedback(
      tone: CalmTone.neutral,
      message:
          'Close to your ${formatWhole(targetKcal)} kcal target for the day.',
    );
  }
  return CalmFeedback(
    tone: CalmTone.neutral,
    message: '${formatWhole(left)} kcal left for the day.',
  );
}
