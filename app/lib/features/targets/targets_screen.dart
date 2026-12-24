import 'dart:async';

import 'package:aurafit/buddies/stages.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/account/account_sheet.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/targets/plan_card.dart';
import 'package:aurafit/features/targets/weekend_flex_card.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:aurafit/services/targets.dart';
import 'package:aurafit/services/today.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The person's daily targets: calories, macros, water and steps.
class TargetsScreen extends ConsumerWidget {
  const TargetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final explained = ref.watch(explainedGoalProvider);
    // Signed in now, or the plan already belongs to an account.
    final inAccount =
        ref.watch(accountProvider).value != null ||
        ref.watch(phoneOwnerProvider).value != null;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.today),
          icon: const AuraIcon(AuraIcons.back),
        ),
        actions: const [AccountButton(), SizedBox(width: 16)],
      ),
      body: switch (explained) {
        AsyncData(value: final plan?) => _Targets(
          plan: plan,
          inAccount: inAccount,
        ),
        AsyncData() => const _NoGoal(),
        AsyncError() => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Your targets couldn’t be loaded.'),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _Targets extends ConsumerWidget {
  const _Targets({required this.plan, required this.inAccount});

  final ExplainedGoal plan;

  /// Whether the plan is kept in an account, or so far only on this phone.
  final bool inAccount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The words under the number need more room at a big font size.
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final day = ref.watch(todayProvider);
    final history = ref.watch(targetHistoryProvider)!;
    final today = history.on(day)!;
    final goal = plan.goal;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        12,
        0,
        12,
        28 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: PlanTitle(goal: goal),
        ),
        const SizedBox(height: 6),
        ...staggered(gap: 8, [
          PlanStage(
            today: today,
            targets: plan.targets,
            height: 300 + 90 * (scale - 1).clamp(0.0, 1.0),
            buddy: BuddyHost(
              who: ref.watch(whoProvider),
              stage: StandStage.new,
            ),
          ),
          PlanTiles(today: today),
          WeekendFlexCard(
            history: history,
            today: day,
            on: goal.weekdayCutKcal != null,
            cutKcal:
                goal.weekdayCutKcal ??
                weekdayRoomKcal(
                  caloriesKcal: goal.caloriesKcal,
                  carbsG: goal.carbsG,
                  floorKcal:
                      plan.targets?.floorKcal ??
                      calorieFloorKcal(ref.watch(profileProvider).value?.sex),
                ),
            onChanged: (on) => unawaited(
              ref.read(profileRepositoryProvider).setWeekendFlex(on: on),
            ),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (inAccount)
                AuraKey('Looks good', onPressed: () => context.go(Routes.today))
              else
                AuraKey(
                  'Save my plan',
                  onPressed: () => context.push(Routes.signIn),
                ),
              const SizedBox(height: 8),
              AuraKey(
                'How we calculated this',
                tone: KeyTone.ice,
                onPressed: () => context.push(Routes.howWeCalculated),
              ),
              const SizedBox(height: 8),
              AuraKey(
                'Change my details',
                tone: KeyTone.ice,
                onPressed: () => context.push(Routes.editDetails),
              ),
              const SizedBox(height: 18),
              Text(
                'AURA isn’t a medical device. If you’re pregnant, under a '
                'doctor’s care or have had an eating disorder, check these '
                'targets with a doctor first.',
                style: AuraType.body(14, height: 1.35, color: AuraColors.soft),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Shown only if the goal is missing, which onboarding never leaves.
class _NoGoal extends StatelessWidget {
  const _NoGoal();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('You don’t have targets yet.'),
          const SizedBox(height: 16),
          AuraKey(
            'Set up my targets',
            onPressed: () => context.go(Routes.onboarding),
          ),
        ],
      ),
    ),
  );
}
