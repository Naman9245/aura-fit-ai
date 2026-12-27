import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:drift/drift.dart';

/// What this phone knows of the plan in its account.
enum AccountPlan {
  /// It's on the phone.
  here,

  /// The account was asked, and has none.
  none,

  /// The account hasn't answered yet. Asking someone for a new plan now
  /// could put it over the one they have.
  unknown,
}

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

  /// Whether the account's plan is here, as sync brings it.
  Stream<AccountPlan> watchPlan() => _plan().watchSingle();

  Future<AccountPlan> plan() => _plan().getSingle();

  /// Sync keeps how far it got in a table with the table's own rows, so
  /// from then on having none means there are none. The profile comes first
  /// and the targets after it: a plan is both.
  Selectable<AccountPlan> _plan() => _db
      .customSelect(
        'SELECT '
        'EXISTS (SELECT 1 FROM profiles WHERE deleted_at IS NULL) AS profile, '
        'EXISTS (SELECT 1 FROM goals '
        'WHERE deleted_at IS NULL AND ended_at IS NULL) AS goal, '
        '(SELECT COUNT(*) FROM sync_cursors '
        "WHERE kind IN ('profiles', 'goals')) = 2 AS asked",
        readsFrom: {_db.profiles, _db.goals, _db.syncCursors},
      )
      .map((row) {
        final asked = row.read<bool>('asked');
        if (row.read<bool>('profile') && (asked || row.read<bool>('goal'))) {
          return AccountPlan.here;
        }
        return asked ? AccountPlan.none : AccountPlan.unknown;
      });

  /// The cursor that says whoever has this phone was told who hears them
  /// when they speak a meal. It goes with their data, so the next one is told
  /// too.
  static const micKind = 'mic';

  Future<bool> knowsWhoListens() async =>
      await (_db.select(
        _db.syncCursors,
      )..where((c) => c.kind.equals(micKind))).getSingleOrNull() !=
      null;

  Future<void> toldWhoListens() => _db
      .into(_db.syncCursors)
      .insert(
        SyncCursorsCompanion.insert(kind: micKind, seq: 1),
        mode: InsertMode.insertOrIgnore,
      );

  /// The cursor that says the server was asked to delete the account, and its
  /// answer hasn't come: it goes in before asking, so an app closed halfway
  /// still knows. Until it's settled nothing goes up. It goes with the data.
  static const _deletionKind = 'deletion';

  SimpleSelectStatement<$SyncCursorsTable, SyncCursorRow> get _deletion =>
      _db.select(_db.syncCursors)..where((c) => c.kind.equals(_deletionKind));

  Future<bool> deletionAsked() async =>
      await _deletion.getSingleOrNull() != null;

  Stream<bool> watchDeletionAsked() =>
      _deletion.watchSingleOrNull().map((row) => row != null);

  Future<void> askingToDelete() => _db
      .into(_db.syncCursors)
      .insert(
        SyncCursorsCompanion.insert(kind: _deletionKind, seq: 1),
        mode: InsertMode.insertOrIgnore,
      );

  /// The account is still there: everything goes on as before.
  Future<void> notDeleted() => (_db.delete(
    _db.syncCursors,
  )..where((c) => c.kind.equals(_deletionKind))).go();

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
      _db.workoutDrafts,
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
