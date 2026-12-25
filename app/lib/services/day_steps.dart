import 'dart:math' as math;

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/models/options.dart';
import 'package:flutter/foundation.dart';

/// How a day's steps came in.
enum StepsBy {
  nobody,
  phone,

  /// Typed in, with what the phone counted since on top.
  hand,

  /// Taken off, which the phone leaves alone.
  removed,
}

/// A day's steps, worked out from every reading of it. Someone may carry two
/// phones, and each counts the same walk, so the readings can't just be added
/// up:
///
/// * What was typed in last is the last word. Of the phones' counts, only
///   those that began after it come on top; typed as nought, nothing does.
/// * Counts that ran at the same time may be of the same steps, so the
///   higher one stands for both. Counts that ran one after the other are of
///   different steps, and add up.
///
/// It comes out the same whichever phone synced first.
@immutable
class DaySteps {
  const DaySteps._({required this.total, required this.by, this.typed});

  factory DaySteps.of(Iterable<HealthSampleRow> readings) {
    HealthSampleRow? typed;
    for (final reading in readings) {
      if (reading.source == SampleSource.phone) continue;
      if (typed == null || _isLater(reading, typed)) typed = reading;
    }
    if (typed != null && typed.value == 0) {
      return DaySteps._(total: 0, by: StepsBy.removed, typed: typed);
    }
    final counts = [
      for (final reading in readings)
        if (reading.source == SampleSource.phone) ?_count(reading, typed),
    ];
    return DaySteps._(
      total: ((typed?.value ?? 0) + _walked(counts)).round(),
      by: typed != null
          ? StepsBy.hand
          : readings.isEmpty
          ? StepsBy.nobody
          : StepsBy.phone,
      typed: typed,
    );
  }

  final int total;
  final StepsBy by;

  /// The number typed in last, if any was.
  final HealthSampleRow? typed;

  /// Two phones can be typed on in the same second. Then the id settles it,
  /// the same way on both.
  static bool _isLater(HealthSampleRow a, HealthSampleRow b) {
    final order = a.measuredAt.compareTo(b.measuredAt);
    return order != 0 ? order > 0 : a.id.compareTo(b.id) > 0;
  }

  /// A phone's count and the time it ran for, or null when it began before
  /// the number was [typed] in, which was meant to replace it.
  static _Count? _count(HealthSampleRow reading, HealthSampleRow? typed) {
    final after = typed?.measuredAt;
    final DateTime from;
    if (reading.startedAt case final startedAt?) {
      if (after != null && startedAt.isBefore(after)) return null;
      from = startedAt;
    } else {
      // Saved before counts kept when they began: it's known to have run
      // from when it was first saved, and it always came after the number.
      from = after != null && after.isAfter(reading.createdAt)
          ? after
          : reading.createdAt;
    }
    final to = reading.measuredAt.isAfter(from) ? reading.measuredAt : from;
    return (from: from, to: to, steps: reading.value);
  }

  /// The most steps that are surely different ones: the best sum of counts
  /// of which no two ran at the same time.
  static double _walked(List<_Count> counts) {
    counts.sort((a, b) {
      final order = a.to.compareTo(b.to);
      return order != 0 ? order : a.from.compareTo(b.from);
    });
    // best[i] is that sum for the first i counts.
    final best = <double>[0];
    for (final (i, count) in counts.indexed) {
      var before = i;
      while (before > 0 && !_isBefore(counts[before - 1], count)) {
        before--;
      }
      best.add(math.max(best[i], best[before] + count.steps));
    }
    return best.last;
  }

  /// Whether [a] was over by the time [b] began.
  static bool _isBefore(_Count a, _Count b) =>
      !a.to.isAfter(b.from) && a.from.isBefore(b.from);
}

typedef _Count = ({DateTime from, DateTime to, double steps});
