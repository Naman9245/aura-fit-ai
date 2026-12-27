import 'dart:async';

import 'package:aurafit/core/config.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_engine.dart';
import 'package:aurafit/data/sync/sync_remote.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where sync stands, for the account sheet.
enum SyncPhase {
  /// No account, or nobody agreed yet to keep this phone's data in it:
  /// nothing leaves the phone.
  off,
  syncing,
  synced,

  /// No connection. It tries again soon while rows wait, and when the app
  /// comes back.
  offline,

  /// The server refused; it tries again like [offline].
  failed,

  /// The phone holds another account's data, which never goes to this one.
  otherAccount,

  /// The account was asked to be deleted and the answer got lost. Nothing goes
  /// up until the server says whether it's there; it's asked again soon.
  deletionUnknown,

  /// It is deleted. The app takes this phone's copy off next.
  deleted,
}

@immutable
class SyncStatus {
  const SyncStatus(
    this.phase, {
    this.lastSynced,
    this.refused = 0,
    this.stillThere = false,
  });

  final SyncPhase phase;

  /// When the last sync finished, while the app has been open.
  final DateTime? lastSynced;

  /// An account that was asked to be deleted turned out not to be.
  final bool stillThere;

  /// How many rows the last sync left here because the server won't take
  /// them as they are. They go once they change.
  final int refused;
}

/// The signed-in account's copy; null in a build without AURA's server.
final syncRemoteProvider = Provider<SyncRemote?>(
  (ref) => SupabaseConfig.isSet ? SupabaseSyncRemote() : null,
);

/// How long after a change sync waits, so a burst of edits goes up at once.
final syncSettleProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 5),
);

/// How long after a failed sync it tries again, while rows wait. With the
/// 15 s request timeout, a log made offline reaches the account within a
/// minute of the network coming back, while the app is open.
final syncRetryProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 20),
);

/// How many rows wait to be sent.
final syncWaitingProvider = StreamProvider<int>(
  (ref) => SyncEngine.watchWaiting(ref.watch(appDatabaseProvider)),
);

final syncControllerProvider = NotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);

/// Keeps the account's copy up to date: right after signing in, when the
/// app opens or comes back, a few seconds after a change or after the sync
/// it came in the middle of, again every 20 s while rows wait after a failed
/// try, and on request. Never with no account.
class SyncController extends Notifier<SyncStatus> {
  Timer? _soon;
  Future<SyncStatus>? _running;
  var _again = false;

  /// Whether something may wait that the sync under way won't send: it was
  /// changed here meanwhile, when its table may have gone already.
  var _more = false;
  var _stopped = false;
  DateTime? _last;

  /// Rows the server refused, and its code for why. They're kept out of later
  /// syncs while the app runs, unless they change or [tryAgain] is asked for.
  /// Each start of the app tries them once more.
  final _refused = <RefusedRow, String?>{};

  /// The ones being tried again just now: refused until the server says
  /// otherwise.
  final _trying = <RefusedRow, String?>{};

  Map<RefusedRow, String?> get refused => {..._trying, ..._refused};

  @override
  SyncStatus build() {
    final account = ref.watch(accountProvider).value;
    final remote = ref.watch(syncRemoteProvider);
    _stopped = false;
    ref.onDispose(() => _soon?.cancel());
    if (account == null || remote == null) {
      return const SyncStatus(SyncPhase.off);
    }

    final waiting = SyncEngine.watchWaiting(ref.watch(appDatabaseProvider))
        .listen((count) {
          if (count == 0) {
            // Nothing to send, but still something to find out.
            if (state.phase != SyncPhase.deletionUnknown) _soon?.cancel();
          } else if (_running != null) {
            _more = true;
          } else {
            _soon?.cancel();
            _soon = Timer(ref.read(syncSettleProvider), syncNow);
          }
        });
    ref.onDispose(waiting.cancel);
    // Just signed in, or just opened: sync now.
    scheduleMicrotask(syncNow);
    return SyncStatus(SyncPhase.syncing, lastSynced: _last);
  }

  /// Syncs now, or once more after the sync under way. Completes when it's
  /// done, with how it went.
  ///
  /// Right after signing in, pass the account [as]: the new sign-in takes a
  /// moment to reach [accountProvider]. And say they [agreed] to keep their
  /// data in it: without that, a phone whose data isn't in an account yet
  /// never sends any.
  Future<SyncStatus> syncNow({Account? as, bool agreed = false}) {
    if (!ref.mounted || _stopped) return Future.value(_stateOrOff);
    final running = _running;
    if (running != null) {
      // One started by itself doesn't know they agreed: theirs comes after.
      if (agreed) return running.then((_) => syncNow(as: as, agreed: true));
      _again = true;
      return running;
    }
    return _running = _runToTheEnd(as, agreed: agreed);
  }

  Future<SyncStatus> _runToTheEnd(Account? as, {required bool agreed}) async {
    SyncStatus? status;
    try {
      return status = await _run(as, agreed: agreed);
    } finally {
      _running = null;
      // At once: from here on, a change starts its own sync.
      if (status != null) _carryOn(status.phase);
    }
  }

  /// After a sync that ended in [phase], sends what still waits: a few
  /// seconds on, or after a failed try, once the network's had a while.
  void _carryOn(SyncPhase phase) {
    final wait = switch (phase) {
      SyncPhase.synced => syncSettleProvider,
      SyncPhase.offline || SyncPhase.failed => syncRetryProvider,
      _ => null,
    };
    if (!_more || wait == null || !ref.mounted || _stopped) return;
    _soon?.cancel();
    _soon = Timer(ref.read(wait), syncNow);
  }

  /// Looks at what waits after [engine]'s sync, and returns how many rows
  /// the server won't take.
  Future<int> _lookAfter(SyncEngine engine) async {
    _more = false;
    final left = await engine.left();
    if (left.sendable > 0) _more = true;
    return left.refused;
  }

  SyncEngine _engine(SyncRemote remote) =>
      SyncEngine(ref.read(appDatabaseProvider), remote, refused: _refused);

  /// Sends [row] again as it is. Returns whether the account took it, or null
  /// when it couldn't be asked.
  Future<bool?> tryAgain(RefusedRow row) async {
    // One under way may be past its table already.
    await _running;
    final code = _trying[row] = _refused.remove(row);
    final status = await syncNow();
    _trying.remove(row);
    if (status.phase == SyncPhase.synced) return !_refused.containsKey(row);
    // Nobody looked at it: it stays what it was.
    _refused.putIfAbsent(row, () => code);
    return null;
  }

  /// Waits for any sync under way, and starts no more until the account
  /// changes: signing out takes the data off the phone next.
  Future<void> stop() async {
    _stopped = true;
    _soon?.cancel();
    await _running;
  }

  /// Goes on after a [stop] that came to nothing.
  Future<SyncStatus> resume() {
    _stopped = false;
    return syncNow();
  }

  SyncStatus get _stateOrOff =>
      ref.mounted ? state : const SyncStatus(SyncPhase.off);

  /// Finds out what became of an [account] that was asked to be deleted.
  /// Returns null when there's nothing in the way of a sync.
  Future<SyncStatus?> _settleDeletion(Account account) async {
    final data = ref.read(accountDataProvider);
    final service = ref.read(accountServiceProvider);
    if (!await data.deletionAsked()) return null;
    // Someone else has signed in: the sync itself sees to that.
    final owner = await data.owner();
    if (owner != null && owner.accountId != account.id) return null;
    if (!ref.mounted) return _stateOrOff;
    state = SyncStatus(SyncPhase.deletionUnknown, lastSynced: _last);
    final found = await service.look();
    if (found == AccountFound.there) await data.notDeleted();
    if (!ref.mounted) return _stateOrOff;
    switch (found) {
      case AccountFound.there:
        state = SyncStatus(
          SyncPhase.syncing,
          lastSynced: _last,
          stillThere: true,
        );
        return null;
      case AccountFound.gone:
        // Once is enough: the app clears the phone when it hears this.
        _stopped = true;
        return state = const SyncStatus(SyncPhase.deleted);
      case AccountFound.unknown:
        if (!_stopped) {
          _soon?.cancel();
          _soon = Timer(ref.read(syncRetryProvider), syncNow);
        }
        return state;
    }
  }

  Future<SyncStatus> _run(Account? as, {required bool agreed}) async {
    _soon?.cancel();
    final account = as ?? ref.read(accountProvider).value;
    final remote = ref.read(syncRemoteProvider);
    if (account == null || remote == null) {
      return const SyncStatus(SyncPhase.off);
    }
    if (state.phase != SyncPhase.deletionUnknown) {
      state = SyncStatus(SyncPhase.syncing, lastSynced: _last);
    }
    if (await _settleDeletion(account) case final status?) return status;
    if (!ref.mounted) return _stateOrOff;
    final engine = _engine(remote);
    var phase = SyncPhase.synced;
    var refused = 0;
    try {
      do {
        _again = false;
        await engine.sync(account.id, email: account.email, agreed: agreed);
        // The shared catalogue, after the account's own rows. With no
        // 'foods' cursor yet (search reads the bundled file, so nothing
        // seeds one), syncCatalogue starts after the bundled copy's seq.
        if (ref.mounted && !_stopped) {
          await ref.read(foodRepositoryProvider).syncCatalogue(remote);
        }
        refused = await _lookAfter(engine);
      } while (_again && ref.mounted && !_stopped);
      _last = clock.now();
    } on SyncException catch (error) {
      phase = switch (error.failure) {
        SyncFailure.offline => SyncPhase.offline,
        SyncFailure.otherAccount => SyncPhase.otherAccount,
        SyncFailure.notAgreed => SyncPhase.off,
        _ => SyncPhase.failed,
      };
      debugPrint('AURA sync: ${phase.name} (${error.detail})');
    } on Exception catch (error) {
      phase = SyncPhase.failed;
      debugPrint('AURA sync: failed (${error.runtimeType})');
    }
    final status = SyncStatus(phase, lastSynced: _last, refused: refused);
    if (!ref.mounted) return status;
    state = status;
    if (phase == SyncPhase.offline || phase == SyncPhase.failed) {
      await _lookAfter(engine);
    }
    return status;
  }
}
