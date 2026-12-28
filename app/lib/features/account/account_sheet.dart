import 'dart:async';

import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/links.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/refused_changes.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/data/sync/sync_engine.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/features/account/refused_sheet.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/services/data_export.dart';
import 'package:aurafit/services/data_restore.dart';
import 'package:aurafit/services/step_counter.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The account, where sync stands, and signing out.
Future<void> showAccountSheet(BuildContext context) =>
    showAuraSheet<void>(context, builder: (context) => const _AccountSheet());

/// Where sync stands, in a line: what's saved, and what's still waiting.
String syncLine(SyncStatus status, int waiting, DateTime now) {
  final changes = waiting == 1 ? '1 change' : '$waiting changes';
  return switch (status.phase) {
    SyncPhase.syncing => 'Saving to your account…',
    // More than those is something new, on its way in a few seconds.
    SyncPhase.synced when waiting > 0 && waiting <= status.refused =>
      '$changes couldn’t be saved to your account. '
          '${waiting == 1 ? 'It’s' : 'They’re'} only on this phone.',
    SyncPhase.synced when waiting > 0 => '$changes waiting to be saved',
    SyncPhase.synced => switch (status.lastSynced) {
      final at? => 'Everything is saved to your account, ${_ago(at, now)}',
      null => 'Everything is saved to your account',
    },
    SyncPhase.offline when waiting > 0 =>
      '$changes waiting: you’re offline. They go up once you’re back.',
    SyncPhase.offline => 'You’re offline.',
    SyncPhase.failed when waiting > 0 =>
      '$changes waiting: your account didn’t take them. Trying again soon.',
    SyncPhase.failed => 'Couldn’t reach your account. Trying again soon.',
    SyncPhase.otherAccount =>
      'This phone’s plan belongs to another account, so it isn’t saved '
          'to this one.',
    SyncPhase.off => 'Not saving to an account.',
    SyncPhase.deletionUnknown =>
      'We don’t know yet whether your account was deleted. Nothing more is '
          'saved to it. We’ll keep checking.',
    SyncPhase.deleted => 'Your account is deleted. Clearing this phone…',
  };
}

String _ago(DateTime at, DateTime now) {
  final minutes = now.difference(at).inMinutes;
  if (minutes < 1) return 'just now';
  if (minutes == 1) return '1 min ago';
  if (minutes < 60) return '$minutes min ago';
  final hours = minutes ~/ 60;
  return hours == 1 ? '1 hour ago' : '$hours hours ago';
}

class _AccountSheet extends ConsumerWidget {
  const _AccountSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider).value;
    final owner = ref.watch(phoneOwnerProvider).value;
    final status = ref.watch(syncControllerProvider);
    final waiting = ref.watch(syncWaitingProvider).value ?? 0;
    final onlyHere = ref.watch(localLogCountProvider).value ?? 0;
    final canSignIn = ref.watch(accountServiceProvider).canSignIn;
    final deleting = ref.watch(deletionAskedProvider).value ?? false;
    final stuck = ref.watch(refusedChangesProvider).value?.length ?? 0;
    final soft = AuraType.body(16, height: 1.35, color: AuraColors.soft);

    final (Widget head, List<Widget> first) = switch ((account, owner)) {
      // Never signed in: everything is on this phone alone.
      (null, null) => (
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHead('Only on this phone'),
            const SizedBox(height: 4),
            Text(
              onlyHere == 0
                  ? 'Your plan is kept on this phone. Sign in to keep it in '
                        'an account too, so a new phone gets it back.'
                  : '${onlyHere == 1 ? '1 log is' : '$onlyHere logs are'} '
                        'only on this phone. Sign in to keep them in an '
                        'account, or export a backup now and then.',
              style: soft,
            ),
            if (canSignIn) ...[
              const SizedBox(height: 14),
              AuraKey(
                'Sign in to keep it safe',
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push(Routes.signIn, extra: const SignInArgs());
                },
              ),
            ],
          ],
        ),
        const [],
      ),
      (null, final owner?) => (
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHead('Signed out'),
            const SizedBox(height: 4),
            Text(
              deleting
                  ? deletionNoAnswer
                  : 'Your session ended. Sign in again to keep saving to '
                        'your account; everything on this phone stays here '
                        'meanwhile.',
              style: soft,
            ),
            const SizedBox(height: 14),
            AuraKey(
              deleting ? 'Sign in to check' : 'Sign in again',
              onPressed: () {
                Navigator.of(context).pop();
                context.go(
                  Routes.signIn,
                  extra: SignInArgs(
                    reason: deleting
                        ? SignInReason.deleting
                        : SignInReason.expired,
                    email: owner.email,
                  ),
                );
              },
            ),
            if (deleting) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => clearThisPhone(context, ref),
                child: const Text('Clear this phone'),
              ),
            ],
          ],
        ),
        const [],
      ),
      (final account?, _) => (
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              account.email ?? 'Signed in',
              style: AuraType.body(
                18,
                weight: FontWeight.w600,
                height: 1.3,
                color: AuraColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AuraIcon(
                  status.phase == SyncPhase.synced && waiting == 0
                      ? AuraIcons.check
                      : AuraIcons.sync,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      syncLine(status, waiting, clock.now()),
                      style: AuraType.body(
                        14,
                        height: 1.3,
                        color: AuraColors.soft,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        [
          if (stuck > 0)
            _Line(
              icon: AuraIcons.shield,
              title:
                  '${stuck == 1 ? '1 entry isn’t' : '$stuck entries aren’t'} '
                  'in your account',
              line: 'See why, and fix it',
              onTap: () => showRefusedSheet(context),
            ),
          _Line(
            icon: AuraIcons.sync,
            title: status.phase == SyncPhase.deletionUnknown
                ? 'Check again'
                : 'Sync now',
            onTap: status.phase == SyncPhase.syncing
                ? null
                : () => ref.read(syncControllerProvider.notifier).syncNow(),
          ),
        ],
      ),
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        head,
        const SizedBox(height: 10),
        ...first,
        _Line(
          icon: AuraIcons.user,
          title: 'My details',
          line: 'Goal, weight, height, diet',
          onTap: () {
            Navigator.of(context).pop();
            context.push(Routes.editDetails);
          },
        ),
        _Line(
          icon: AuraIcons.download,
          title: 'Export my data',
          line: 'Every meal, weigh-in and workout',
          onTap: () => exportMyData(context, ref),
        ),
        _Line(
          icon: AuraIcons.upload,
          title: 'Restore from a backup',
          onTap: () => restoreMyData(context, ref),
        ),
        _Line(
          icon: AuraIcons.play,
          title: 'Watch the intro again',
          onTap: () {
            Navigator.of(context).pop();
            context.push(Routes.intro, extra: true);
          },
        ),
        const _CrashReportsTile(),
        if (account != null) ...[
          _Line(
            icon: AuraIcons.exit,
            title: 'Sign out',
            onTap: () => signOut(context, ref),
          ),
          _Line(
            icon: AuraIcons.trash,
            title: 'Delete account',
            onTap: () => deleteAccount(context, ref),
          ),
        ],
        const SizedBox(height: 4),
        const LegalLinks(),
      ],
    );
  }
}

/// A row that does something: a round icon, what it is, and an arrow.
class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.title,
    required this.onTap,
    this.line,
  });

  final AuraIcons icon;
  final String title;
  final String? line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: AuraRow(
      leading: IconSquare(icon, size: 44, round: true),
      title: title,
      maxTitleLines: null,
      subtitle: line,
      minHeight: 59,
      onTap: onTap,
      trailing: const [AuraIcon(AuraIcons.right, size: 20)],
    ),
  );
}

/// "Send crash reports", in builds that can send them. A report holds where
/// the app failed and the error's type, never meals or the email address.
class _CrashReportsTile extends ConsumerStatefulWidget {
  const _CrashReportsTile();

  @override
  ConsumerState<_CrashReportsTile> createState() => _CrashReportsTileState();
}

class _CrashReportsTileState extends ConsumerState<_CrashReportsTile> {
  late bool _on = ref.read(crashReportsProvider).on;

  @override
  Widget build(BuildContext context) {
    final reports = ref.watch(crashReportsProvider);
    if (!reports.available) return const SizedBox.shrink();
    return MergeSemantics(
      child: AuraRow(
        leading: const IconSquare(AuraIcons.shield, size: 44, round: true),
        title: 'Send crash reports',
        subtitle:
            'Only where the app broke and the phone model. Never your meals '
            'or email.',
        trailing: [
          Switch(
            value: _on,
            onChanged: (on) {
              setState(() => _on = on);
              unawaited(reports.turn(on: on));
            },
          ),
        ],
      ),
    );
  }
}

/// Signs out after checking, and takes the account's data off this phone:
/// the next account starts from nothing. Changes that haven't reached the
/// account are named first, since signing out loses them.
Future<void> signOut(BuildContext context, WidgetRef ref) async {
  final db = ref.read(appDatabaseProvider);
  final (waiting, workout, deleting) = await (
    SyncEngine.watchWaiting(db).first,
    WorkoutRepository(db).draft(),
    ref.read(accountDataProvider).deletionAsked(),
  ).wait;
  if (!context.mounted) return;
  final changes = waiting == 1 ? '1 change hasn’t' : '$waiting changes haven’t';
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(
        'Sign out?',
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(maxScaleFactor: 1.15),
      ),
      content: Text(
        [
          if (deleting)
            'We don’t know yet whether your account was deleted. Signing out '
                'clears this phone, and it can’t be undone.'
          else if (waiting > 0)
            '$changes reached your account yet. Signing out now loses '
                '${waiting == 1 ? 'it' : 'them'}.'
          else
            'Your plan stays in your account and comes back when you sign '
                'in. It leaves this phone.',
          if (workout != null)
            'The workout you have open isn’t saved yet, so it goes too.',
        ].join(' '),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(waiting > 0 ? 'Stay signed in' : 'Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(waiting > 0 ? 'Sign out anyway' : 'Sign out'),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return;
  // The sheet closes now, and its ref with it, so take what's needed first.
  final router = GoRouter.of(context);
  final left = leaveAccount(ref);
  Navigator.of(context).pop();
  await left;
  router.go(Routes.onboarding);
}

/// Signs out and takes the account's data off this phone. It's done with
/// [ref] before it first waits, so the screen can close meanwhile.
Future<void> leaveAccount(WidgetRef ref) => _leaving(ref)();

/// [leaveAccount], for later: it needs nothing more of [ref].
Future<void> Function() _leaving(WidgetRef ref) {
  final sync = ref.read(syncControllerProvider.notifier);
  final data = ref.read(accountDataProvider);
  final service = ref.read(accountServiceProvider);
  final steps = ref.read(stepCounterProvider);
  final share = ref.read(shareServiceProvider);
  return () async {
    // Nothing syncs while the data comes off, and it comes off before the
    // session ends, so nothing mistakes this for a session that lapsed.
    await sync.stop();
    stopPhoneSteps(steps);
    clearExports(share);
    await data.removeAll();
    await service.signOut();
  };
}

/// Said when the account was asked to be deleted, no answer came, and then the
/// session ended, so the phone can't ask any more.
const deletionNoAnswer =
    'You asked to delete your account, but the answer never reached this '
    'phone, and now you’re signed out. It’s probably gone, but we can’t be '
    'sure. Sign in to check: if that works, your account is still there.';

/// Takes everything off this phone after checking, for someone who can't find
/// out whether their account is gone.
Future<void> clearThisPhone(BuildContext context, WidgetRef ref) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: const Text('Clear this phone?'),
      content: const Text(
        'Your plan and everything you logged come off this phone. It can’t '
        'be undone. If your account wasn’t deleted, what’s saved in it stays '
        'there until you sign in and delete it.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: AuraColors.amber),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Clear it'),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return;
  final router = GoRouter.of(context);
  await leaveAccount(ref);
  router.go(Routes.onboarding);
}

/// What deleting an account takes with it.
const deletionText =
    'This deletes your account and everything saved in it: your profile, '
    'targets, meals, water, steps, weigh-ins, workouts and training plan. '
    'Export your data first if you want a copy. It clears this phone too. '
    'It can’t be undone. Files you exported and saved somewhere stay there.';

/// Deletes the account on the server, with everything in it, after a
/// clear warning, then clears this phone. It says only what's known: that
/// nothing was deleted when it was never asked for or was refused, and that
/// nobody knows when the answer got lost. Then nothing goes up any more, and
/// sync keeps asking until it's settled ([SyncPhase.deletionUnknown]).
Future<void> deleteAccount(BuildContext context, WidgetRef ref) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      // On a small phone with large text, the end of it would be cut off.
      scrollable: true,
      title: Text(
        'Delete your account?',
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(maxScaleFactor: 1.15),
      ),
      content: const Text(deletionText),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: AuraColors.amber),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Delete everything'),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return;
  // The sheet closes once it's done, and its ref with it, so take what's
  // needed first.
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final sync = ref.read(syncControllerProvider.notifier);
  final data = ref.read(accountDataProvider);
  final service = ref.read(accountServiceProvider);
  final leave = _leaving(ref);

  // Over the sheet, which stays if this fails.
  unawaited(
    showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      // Back doesn't close it: what follows closes it, and the sheet.
      builder: (_) => const PopScope(
        canPop: false,
        child: AlertDialog(
          scrollable: true,
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 20),
              Expanded(child: Text('Deleting your account…')),
            ],
          ),
        ),
      ),
    ),
  );
  // Nothing goes up from here on: it could land in an account that's going.
  await sync.stop();
  final askedBefore = await data.deletionAsked();
  await data.askingToDelete();
  try {
    await service.deleteAccount();
  } on AccountException catch (error) {
    // Not asked for this time doesn't settle an earlier try.
    final known =
        error.failure == AccountFailure.failed ||
        (error.failure == AccountFailure.offline && !askedBefore);
    if (known) await data.notDeleted();
    unawaited(sync.resume());
    if (!navigator.mounted) return;
    navigator.pop();
    if (known) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error.failure == AccountFailure.offline
                ? 'Your account couldn’t be reached, so nothing was deleted. '
                      'Try again once you’re online.'
                : 'Your account couldn’t be deleted. It’s still there, with '
                      'everything in it. Please try again.',
          ),
        ),
      );
      return;
    }
    await showDialog<void>(
      context: navigator.context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('We don’t know yet'),
        content: const Text(
          'We asked for your account to be deleted, but the answer didn’t '
          'reach this phone. It may be gone, or it may still be there.\n\n'
          'Nothing more is saved to it for now. The app keeps checking while '
          'you’re online. Once we know it’s gone, this phone is cleared too. '
          'If it’s still there, we’ll tell you.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return;
  }
  // Gone on the server. Now the phone's copy.
  await leave();
  // The app was closed meanwhile: there's nothing left to close.
  if (!navigator.mounted) return;
  navigator
    ..pop() // the progress dialog
    ..pop(); // the sheet
  router.go(Routes.onboarding);
  messenger.showSnackBar(
    const SnackBar(
      content: Text('Your account and everything in it are deleted.'),
    ),
  );
}

/// Builds JSON and CSV exports from the phone's database and opens the share
/// sheet (PRD A6). Works offline.
Future<void> exportMyData(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final exporter = ref.read(dataExporterProvider);
  final share = ref.read(shareServiceProvider);
  try {
    final files = await exporter.buildExport();
    await share.shareFiles(files);
  } catch (error, stack) {
    reportAuraError(error, stack, where: 'account.export');
    if (!context.mounted) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Your export couldn’t be prepared. Please try again.'),
      ),
    );
  }
}

const _tooBig = 'It’s too big to be an AURA FIT AI backup.';

/// Puts a backup (the JSON from "Export my data") back on this phone, after
/// saying what it does. It only adds; nothing here is replaced.
Future<void> restoreMyData(BuildContext context, WidgetRef ref) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(
        'Restore from a backup?',
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(maxScaleFactor: 1.15),
      ),
      content: const Text(
        'Pick the .json file from "Export my data". Its meals, weigh-ins, '
        'workouts and saved meals are added to this phone. Nothing already '
        'here is replaced or doubled.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Pick the file'),
        ),
      ],
    ),
  );
  if (go != true || !context.mounted) return;

  Future<void> tell(String title, String message) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  final String? text;
  try {
    text = await ref.read(filePickingProvider).pickText();
  } on PlatformException catch (error) {
    if (!context.mounted) return;
    await tell(
      'Couldn’t open that file',
      error.code == 'too_big'
          ? _tooBig
          : 'Try picking it again, or from another folder.',
    );
    return;
  }
  if (text == null || !context.mounted) return;
  try {
    final report = await ref.read(dataRestorerProvider).restore(text);
    if (!context.mounted) return;
    await tell(report.title, report.summary);
  } on BackupTooBigException {
    if (!context.mounted) return;
    await tell('Couldn’t open that file', _tooBig);
  } on NotABackupException {
    if (!context.mounted) return;
    await tell(
      'Not an AURA FIT AI backup',
      'Pick the .json file that "Export my data" made. The .csv file is '
          'for spreadsheets and can’t be restored.',
    );
  } catch (error, stack) {
    reportAuraError(error, stack, where: 'account.restore');
    if (!context.mounted) return;
    await tell(
      'Couldn’t restore it',
      'This phone couldn’t save it, so nothing was added and your diary is as '
          'it was. Check that the phone has free space, then try again.',
    );
  }
}

/// The account button: opens the account sheet, with a dot when more than
/// [unsafeLogs] logs are kept only on this phone, or the account won't take
/// something.
class AccountButton extends ConsumerWidget {
  const AccountButton({super.key});

  /// How many logs only on this phone earn the dot.
  static const unsafeLogs = 20;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider).value;
    final owner = ref.watch(phoneOwnerProvider).value;
    final email = account?.email ?? owner?.email;
    // Signed in: saved as it goes. Signed out with an account: what's
    // waiting. Never signed in: every log is only here.
    final unsafe = account != null
        ? 0
        : owner != null
        ? ref.watch(syncWaitingProvider).value ?? 0
        : ref.watch(localLogCountProvider).value ?? 0;
    final stuck = account == null
        ? 0
        : ref.watch(refusedChangesProvider).value?.length ?? 0;
    final warn = stuck > 0 || unsafe > unsafeLogs;
    return Pressable(
      child: Stack(
        children: [
          IconButton(
            onPressed: () => showAccountSheet(context),
            tooltip: stuck > 0
                ? 'Account: '
                      '${stuck == 1 ? '1 entry isn’t' : '$stuck entries aren’t'} '
                      'saved in it'
                : warn
                ? 'Account: $unsafe logs only on this phone'
                : 'Account',
            style: IconButton.styleFrom(
              backgroundColor: AuraColors.ice,
              foregroundColor: AuraColors.volt,
              fixedSize: const Size(44, 44),
              padding: EdgeInsets.zero,
            ),
            icon: email == null || email.isEmpty
                ? const AuraIcon(AuraIcons.user, size: 22)
                : Text(
                    email.characters.first.toUpperCase(),
                    textScaler: TextScaler.noScaling,
                    style: AuraType.body(
                      18,
                      weight: FontWeight.w600,
                      height: 1.1,
                      color: AuraColors.volt,
                    ),
                  ),
          ),
          if (warn)
            Positioned(
              right: 1,
              top: 1,
              child: IgnorePointer(
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: AuraColors.volt,
                    shape: BoxShape.circle,
                    border: Border.all(color: AuraColors.white, width: 2),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
