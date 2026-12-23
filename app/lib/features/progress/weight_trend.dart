import 'package:aurafit/core/format.dart';
import 'package:aurafit/data/db/app_database.dart';

/// Each weigh-in's 7-day average: the mean of the weigh-ins in the week up
/// to and including it, which smooths out water and salt (PRD D3).
List<double> sevenDayAverages(List<WeightLogRow> weighIns) => [
  for (final row in weighIns)
    () {
      final from = DateTime(row.day.year, row.day.month, row.day.day - 6);
      final week = [
        for (final other in weighIns)
          if (!other.day.isBefore(from) && !other.day.isAfter(row.day))
            other.weightKg,
      ];
      return week.reduce((a, b) => a + b) / week.length;
    }(),
];

/// How the latest weigh-in compares with the first one in the trend, in
/// plain words: up, down or the same, never good or bad.
String weightChangeLine(List<WeightLogRow> weighIns) {
  if (weighIns.length < 2) {
    return 'Your first weigh-in. The line starts from the next one.';
  }
  final first = weighIns.first;
  final change = weighIns.last.weightKg - first.weightKg;
  final since = formatDayMonth(first.day);
  final kg = formatDecimal(change.abs(), places: 1);
  if (kg == '0') return 'The same as on $since';
  return '$kg kg ${change < 0 ? 'down' : 'up'} since $since';
}
