import 'package:aurafit/core/links.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/account_data.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/services/data_export.dart';
import 'package:aurafit/services/step_counter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// How long the first sync after signing in is waited for with a plan on the
/// phone. Past it, the app opens anyway and sync carries on behind it.
const _savingWait = Duration(seconds: 20);

/// The same with no plan here. Past it, [Routes.yourPlan] says what's going
/// on for as long as it takes.
const _lookingWait = Duration(seconds: 3);

/// Asks someone who got into [account] without the consent box, by way of a
/// forgotten password, before anything of theirs is kept in it. Someone whose
/// plan is in it already agreed back then.
///
/// Without a yes they're signed out again, with their new password saved, and
/// the plan on the phone stays only there. Then the app has moved on to what
/// it opens to signed out.
Future<bool> agreesToKeepInAccount(
  BuildContext context,
  WidgetRef ref,
  Account account,
) async {
  final service = ref.read(accountServiceProvider);
  final profiles = ref.read(profileRepositoryProvider);
  final owner = await ref.read(accountDataProvider).owner();
  if (owner?.accountId == account.id) return true;
  if (!context.mounted) return false;
  final agreed = await showDialog<bool>(
    context: context,
    // A stray tap beside it isn't an answer.
    barrierDismissible: false,
    builder: (context) => const _ConsentDialog(),
  );
  if (agreed ?? false) return true;
  await service.signOut();
  final hasProfile = await profiles.hasProfile();
  if (!context.mounted) return false;
  if (owner != null) {
    context.go(
      Routes.signIn,
      extra: const SignInArgs(reason: SignInReason.otherAccount),
    );
  } else {
    context.go(hasProfile ? Routes.today : Routes.onboarding);
  }
  return false;
}

/// The step after any sign-in, once they've agreed to keep their data in the
/// account: the plan saved on this phone goes up to it, or the account's
/// comes down, then the targets open. When the account has no plan yet,
/// onboarding opens instead, and until it's known, a page that waits for it.
Future<void> finishSignIn(
  BuildContext context,
  WidgetRef ref,
  Account account,
) async {
  // Taken now: the screen can close while the sync runs, and its ref with
  // it.
  final controller = ref.read(syncControllerProvider.notifier);
  final data = ref.read(accountDataProvider);
  final service = ref.read(accountServiceProvider);
  final steps = ref.read(stepCounterProvider);
  final share = ref.read(shareServiceProvider);

  final status = await _firstSync(controller, data, account);
  if (status.phase == SyncPhase.otherAccount) {
    final owner = await data.owner();
    final deleting = await data.deletionAsked();
    if (!context.mounted) return;
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => _OtherAccountDialog(
        owner: owner?.email,
        signingIn: account.email,
        deleting: deleting,
      ),
    );
    if (remove != true) {
      await service.signOut();
      if (context.mounted) {
        // Not "Sign in again": its "Not now" would open the other plan.
        context.go(
          Routes.signIn,
          extra: const SignInArgs(reason: SignInReason.otherAccount),
        );
      }
      return;
    }
    stopPhoneSteps(steps);
    clearExports(share);
    await data.removeAll();
    await _firstSync(controller, data, account);
  }
  final plan = await data.plan();
  if (context.mounted) context.go(Routes.forPlan(plan));
}

Future<SyncStatus> _firstSync(
  SyncController controller,
  AccountData data,
  Account account,
) async {
  final hasPlan = await data.plan() == AccountPlan.here;
  return controller
      .syncNow(as: account, agreed: true)
      .timeout(
        hasPlan ? _savingWait : _lookingWait,
        onTimeout: () => const SyncStatus(SyncPhase.syncing),
      );
}

/// The consent box's words, asked on their own.
class _ConsentDialog extends StatelessWidget {
  const _ConsentDialog();

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Keep your plan in your account?'),
    content: const Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Your new password is saved. One more thing before you go in. '
          'Without it you stay signed out, and your plan stays only on this '
          'phone.',
        ),
        SizedBox(height: 12),
        Text(consentText),
        SizedBox(height: 4),
        LegalLinks(),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('Not now'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(true),
        child: const Text('I agree'),
      ),
    ],
  );
}

/// This phone holds another account's data: it never goes to the one
/// signing in, so it has to come off the phone first.
class _OtherAccountDialog extends StatelessWidget {
  const _OtherAccountDialog({
    required this.owner,
    required this.signingIn,
    required this.deleting,
  });

  final String? owner;
  final String? signingIn;

  /// They asked for the other account to be deleted, and it may be gone.
  final bool deleting;

  @override
  Widget build(BuildContext context) {
    final whose = owner == null ? 'another account' : owner!;
    final who = signingIn == null ? 'this account' : signingIn!;
    return AlertDialog(
      title: const Text('This phone has another account’s plan'),
      scrollable: true,
      content: Text(
        deleting
            ? 'The plan on this phone belongs to the account you asked to '
                  'delete. We never heard whether it’s gone. To use $who '
                  'here, remove that plan from this phone first. It can’t be '
                  'undone.'
            : 'The plan on this phone belongs to $whose. To use $who here, '
                  'remove it from this phone first. It stays in its own '
                  'account, apart from anything that hasn’t reached that '
                  'account yet.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Remove it'),
        ),
      ],
    );
  }
}
