import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:drift/drift.dart';

/// An account's data on this phone, as one thing: whose it is, and taking
/// it all off the phone.
class AccountData {
  AccountData(this._db);

  final AppDatabase _db;

  /// The account the phone's data belongs to, once it has synced.
  Future<SyncAccountRow?> owner() =>
      _db.select(_db.syncAccount).getSingleOrNull();

  Stream<SyncAccountRow?> watchOwner() =>
      _db.select(_db.syncAccount).watchSingleOrNull();

  /// Removes everything of the account's from this phone: its rows, how far
  /// sync got, and whose they were. The account's copy keeps them all.
  ///
  /// The phone's own step count can't be emptied, so in the same go it stops
  /// being anyone's: [LogRepository.startPhoneSteps] says from when it counts
  /// again, and a reading still under way finds it's too late.
  Future<void> removeAll() => _db.transaction(() async {
    for (final table in <TableInfo<Table, Object?>>[
      _db.profiles,
      _db.goals,
      _db.weightLogs,
      _db.mealEntries,
      _db.savedMealItems,
      _db.savedMeals,
      _db.healthSamples,
      _db.workoutSessions,
      _db.syncCursors,
      _db.syncAccount,
    ]) {
      await _db.delete(table).go();
    }
    await _db
        .into(_db.syncCursors)
        .insert(
          SyncCursorsCompanion.insert(
            kind: LogRepository.phoneStepsKind,
            seq: LogRepository.phoneStepsNobodys,
          ),
        );
  });
}
