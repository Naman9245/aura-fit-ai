import 'package:aurafit/data/account_data.dart';
import 'package:aurafit/features/account/code_screen.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/features/account/your_plan_screen.dart';
import 'package:aurafit/features/food/food_screen.dart';
import 'package:aurafit/features/nutrition/log_meal_screen.dart';
import 'package:aurafit/features/profile/edit_details_screen.dart';
import 'package:aurafit/features/progress/progress_screen.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/features/story/handover_screen.dart';
import 'package:aurafit/features/story/story_screen.dart';
import 'package:aurafit/features/story/story_seen.dart';
import 'package:aurafit/features/targets/how_we_calculated_screen.dart';
import 'package:aurafit/features/targets/targets_screen.dart';
import 'package:aurafit/features/today/today_screen.dart';
import 'package:aurafit/features/train/train_screen.dart';
import 'package:aurafit/features/train/routine_editor.dart';
import 'package:aurafit/features/train/workout_screen.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

abstract final class Routes {
  static const intro = '/intro';
  static const onboarding = '/onboarding';
  static const handover = '/day-60';
  static const today = '/today';
  static const train = '/train';
  static const food = '/food';
  static const progress = '/progress';
  static const logMeal = '/log-meal';
  static const workout = '/workout';
  static const editWorkout = '/workout/edit';
  static const editDetails = '/edit-details';
  static const targets = '/targets';
  static const howWeCalculated = '/targets/how';
  static const signIn = '/sign-in';
  static const code = '/sign-in/code';
  static const yourPlan = '/your-plan';

  /// Where someone signed in goes: the questions only once their account is
  /// known to have no plan.
  static String forPlan(AccountPlan plan) => switch (plan) {
    AccountPlan.here => today,
    AccountPlan.none => onboarding,
    AccountPlan.unknown => yourPlan,
  };
}

/// The app's screens, starting at [initialLocation]: the opening and its
/// questions until someone has targets, sign-in while they're kept only on
/// the phone, then the four tabs from Today. Everything else opens over the
/// tabs. [initialExtra] is the first screen's arguments.
///
/// [initialLocation] always wins over a route the phone hands the app as it
/// starts: it's where whose plan this is was checked.
GoRouter buildRouter({
  required String initialLocation,
  Object? initialExtra,
}) => GoRouter(
  initialLocation: initialLocation,
  initialExtra: initialExtra,
  overridePlatformDefaultLocation: true,
  routes: [
    GoRoute(
      path: Routes.intro,
      pageBuilder: (context, state) => _AtOncePage(
        child: switch (state.extra) {
          final StoryThen then => StoryScreen(
            from: StoryStart.update,
            then: then,
          ),
          true => const StoryScreen(from: StoryStart.replay),
          _ => const StoryScreen(),
        },
      ),
    ),
    GoRoute(
      path: Routes.onboarding,
      pageBuilder: (context, state) =>
          const _AtOncePage(child: StoryScreen(from: StoryStart.questions)),
    ),
    GoRoute(
      path: Routes.handover,
      pageBuilder: (context, state) =>
          const _AtOncePage(child: HandoverScreen()),
    ),
    StatefulShellRoute(
      pageBuilder: (context, state, shell) =>
          _AtOncePage(child: AppShell(shell: shell)),
      navigatorContainerBuilder: (context, shell, children) =>
          TabsContainer(currentIndex: shell.currentIndex, children: children),
      // In AppTab's order.
      branches: [
        _tab(Routes.today, const TodayScreen()),
        _tab(Routes.train, const TrainScreen()),
        _tab(Routes.food, const FoodScreen()),
        _tab(Routes.progress, const ProgressScreen()),
      ],
    ),
    GoRoute(
      path: Routes.logMeal,
      builder: (context, state) => LogMealScreen(
        args: state.extra as LogMealArgs? ?? const LogMealArgs(),
      ),
    ),
    GoRoute(
      path: Routes.workout,
      builder: (context, state) =>
          WorkoutScreen(args: state.extra! as WorkoutArgs),
    ),
    GoRoute(
      path: Routes.editWorkout,
      builder: (context, state) =>
          RoutineEditorScreen(args: state.extra! as RoutineEditorArgs),
    ),
    GoRoute(
      path: Routes.editDetails,
      builder: (context, state) => const EditDetailsScreen(),
    ),
    GoRoute(
      path: Routes.targets,
      builder: (context, state) => const TargetsScreen(),
      routes: [
        GoRoute(
          path: 'how',
          builder: (context, state) => const HowWeCalculatedScreen(),
        ),
      ],
    ),
    GoRoute(
      path: Routes.signIn,
      builder: (context, state) =>
          SignInScreen(args: state.extra as SignInArgs? ?? const SignInArgs()),
      routes: [
        GoRoute(
          path: 'code',
          builder: (context, state) =>
              CodeScreen(args: state.extra! as CodeArgs),
        ),
      ],
    ),
    GoRoute(
      path: Routes.yourPlan,
      builder: (context, state) => const YourPlanScreen(),
    ),
  ],
);

/// A page that's there at once, with no transition of its own: the opening
/// and the tabs arrive in their own way. Pages pushed over it still slide.
class _AtOncePage extends Page<void> {
  const _AtOncePage({required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _AtOnceRoute(this);
}

class _AtOnceRoute extends PageRoute<void> with MaterialRouteTransitionMixin {
  _AtOnceRoute(_AtOncePage page) : super(settings: page);

  @override
  Widget buildContent(BuildContext context) => (settings as _AtOncePage).child;

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  bool get maintainState => true;
}

StatefulShellBranch _tab(String path, Widget screen) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (context, state) => screen)],
);

/// Helper type reference so GoRouter `push<UndoAction>` resolves cleanly.
typedef MealLogUndo = UndoAction;
