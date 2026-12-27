import 'package:aurafit/core/format.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/db/converters.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/data/sync/sync_engine.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Something of theirs the account won't take as it is: what it is, and why,
/// in words for them.
@immutable
class RefusedChange {
  const RefusedChange({
    required this.row,
    required this.name,
    required this.why,
    this.day,
    this.canRemove = true,
  });

  final RefusedRow row;

  /// "Dal", "Weigh-in, 72.5 kg".
  final String name;

  /// Its diary day, for what has one.
  final DateTime? day;
  final String why;

  /// The plan in use can only be changed: the app needs one.
  final bool canRemove;

  String get table => row.$1;
  String get id => '${row.$2}';
}

/// What a server's [code] means for someone reading it. The code says which
/// kind of rule was broken, never what was in the row.
String whyRefused(String? code) => switch (code) {
  // foreign_key_violation
  '23503' =>
    'It belongs to something your account doesn’t have, like a food '
        'it doesn’t know yet.',
  // not_null_violation
  '23502' => 'Something in it is missing.',
  // string_data_right_truncation
  '22001' => 'Its text is too long.',
  // check_violation, numeric_value_out_of_range
  '23514' ||
  '22003' => 'A number or a choice in it is outside what your account takes.',
  _ => 'Your account can’t read it.',
};

/// Finds what the server refused among the diary's rows, and lets go of it.
class RefusedChanges {
  const RefusedChanges(this._db);

  final AppDatabase _db;
  static const _dates = DateConverter();

  /// The ones of [refused] still here as they were refused. One that's been
  /// edited or removed since is on its way, so it isn't among them.
  Stream<List<RefusedChange>> watch(Map<RefusedRow, String?> refused) =>
      refused.isEmpty
      ? Stream.value(const [])
      : _db
            .customSelect('SELECT 1', readsFrom: _db.allTables.toSet())
            .watch()
            .asyncMap((_) => find(refused));

  Future<List<RefusedChange>> find(Map<RefusedRow, String?> refused) async => [
    for (final MapEntry(key: row, value: code) in refused.entries)
      ?await _find(row, code),
  ];

  Future<RefusedChange?> _find(RefusedRow row, String? code) async {
    final (table, key, updatedAt) = row;
    final from = table == 'saved_meal_items'
        ? 'SELECT item.*, meal.name AS meal_name FROM saved_meal_items item '
              'LEFT JOIN saved_meals meal ON meal.id = item.saved_meal_id '
              'WHERE item.id = ? AND item.updated_at = ? AND item.dirty = 1'
        : 'SELECT * FROM $table WHERE id = ? AND updated_at = ? AND dirty = 1';
    final found = await _db
        .customSelect(
          from,
          variables: [Variable<Object>(key), Variable<Object>(updatedAt)],
        )
        .getSingleOrNull();
    if (found == null) return null;
    final data = found.data;
    if (data['deleted_at'] != null) return null;
    double number(String column) => (data[column]! as num).toDouble();
    final activeGoal = table == 'goals' && data['ended_at'] == null;
    final name = switch (table) {
      'profiles' => 'Your details',
      'goals' => activeGoal ? 'Your targets' : 'Earlier targets',
      'weight_logs' => 'Weigh-in, ${formatDecimal(number('weight_kg'))} kg',
      'saved_meals' => 'Saved meal: ${data['name']}',
      'saved_meal_items' =>
        '${data['name']}, in the saved meal ${data['meal_name'] ?? ''}'.trim(),
      'health_samples' when data['metric'] == 'water_ml' =>
        'Water, ${formatWhole(number('value').round())} ml',
      'health_samples' => 'Steps, ${formatWhole(number('value').round())}',
      'workout_sessions' => '${data['title']}',
      _ => '${data['name']}',
    };
    return RefusedChange(
      row: row,
      name: name,
      day: switch (data['day']) {
        final String day => _dates.fromSql(day),
        _ => null,
      },
      why: whyRefused(code),
      canRemove: table != 'profiles' && !activeGoal,
    );
  }

  /// Removes [change] here. Sync then takes any older version of it out of the
  /// account too. A saved meal goes with its foods.
  Future<void> remove(RefusedChange change) => _db.transaction(() async {
    final now = clock.now().millisecondsSinceEpoch ~/ 1000;
    Future<void> remove(String table, String where) => _db.customUpdate(
      'UPDATE $table SET deleted_at = ?, dirty = 1, '
      'updated_at = MAX(updated_at + 1, ?) '
      'WHERE $where = ? AND deleted_at IS NULL',
      variables: [Variable(now), Variable(now), Variable(change.id)],
      updates: {_db.allTables.firstWhere((it) => it.actualTableName == table)},
    );
    await remove(change.table, 'id');
    if (change.table == 'saved_meals') {
      await remove('saved_meal_items', 'saved_meal_id');
    }
  });
}

/// Everything the account won't take as it is, kept up to date.
final refusedChangesProvider = StreamProvider<List<RefusedChange>>((ref) {
  // What the last sync was refused comes with where it stands.
  ref.watch(syncControllerProvider);
  final refused = ref.read(syncControllerProvider.notifier).refused;
  return RefusedChanges(ref.watch(appDatabaseProvider)).watch(refused);
});
