import 'dart:async';

import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/account_data.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/features/account/account_sheet.dart';
import 'package:aurafit/features/account/ledged_page.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Signed in, with no plan on the phone, and the account hasn't said yet
/// whether it has one: on a slow connection, or with none. It waits for as
/// long as that takes and tries again by itself, as asking for a new plan
/// here could put that one over the one they have.
class YourPlanScreen extends ConsumerStatefulWidget {
  const YourPlanScreen({super.key});

  @override
  ConsumerState<YourPlanScreen> createState() => _YourPlanScreenState();
}

class _YourPlanScreenState extends ConsumerState<YourPlanScreen> {
  Timer? _again;
  var _leaving = false;

  @override
  void initState() {
    super.initState();
    ref
      ..listenManual(
        accountPlanProvider,
        (_, plan) => _open(plan.value),
        fireImmediately: true,
      )
      ..listenManual(
        syncControllerProvider,
        (_, status) => _tryLater(status.phase),
        fireImmediately: true,
      );
  }

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  /// Goes on once it's known, even with the rest of the diary still coming.
  void _open(AccountPlan? plan) {
    if (plan == null || plan == AccountPlan.unknown) return;
    // Not while the page is still being built.
    scheduleMicrotask(() {
      if (mounted && !_leaving) context.go(Routes.forPlan(plan));
    });
  }

  /// Sync only tries again by itself while there's something to send, and
  /// here there's nothing yet.
  void _tryLater(SyncPhase phase) {
    _again?.cancel();
    if (phase == SyncPhase.offline || phase == SyncPhase.failed) {
      _again = Timer(ref.read(syncRetryProvider), _look);
    }
  }

  void _look() {
    if (!mounted || _leaving) return;
    unawaited(ref.read(syncControllerProvider.notifier).syncNow());
  }

  Future<void> _signOut() async {
    setState(() => _leaving = true);
    _again?.cancel();
    await leaveAccount(ref);
    if (mounted) context.go(Routes.onboarding);
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    // The session can end while it waits. Nothing more comes then.
    final ended = !_leaving && account.hasValue && account.value == null;
    final phase = ref.watch(syncControllerProvider.select((s) => s.phase));
    final problem = ended
        ? 'Your session ended. Sign out, then sign in again to bring your '
              'plan here.'
        : switch (phase) {
            SyncPhase.offline =>
              'You’re offline. We’ll look again once you’re back.',
            SyncPhase.failed =>
              'Couldn’t reach your account. We’ll try again soon.',
            _ => null,
          };
    return LedgedPage(
      title: 'Looking for your plan',
      subtitle:
          'We’re checking your account. On a slow connection this can take '
          'a while.',
      says: problem == null ? 'Just a moment!' : 'I’ll keep trying!',
      children: [
        if (problem != null) ...[
          FormProblem(problem),
          const SizedBox(height: 14),
        ],
        if (!ended)
          AuraKey(
            problem == null ? 'Looking…' : 'Try again',
            onPressed: problem == null || _leaving ? null : _look,
          ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: _leaving ? null : _signOut,
          child: Text(_leaving ? 'Signing out…' : 'Sign out'),
        ),
      ],
    );
  }
}
