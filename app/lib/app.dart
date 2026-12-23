import 'package:aurafit/buddies/gaze.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_theme.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/features/opening/opening.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/services/home_widget.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class AuraApp extends ConsumerStatefulWidget {
  const AuraApp({
    super.key,
    required this.startAt,
    this.startExtra,
    this.opening,
  });

  /// The first screen, from [startingPoint] in main.dart.
  final String startAt;

  /// The first screen's arguments.
  final Object? startExtra;

  /// How the first screen arrives. None when it has an opening of its own,
  /// and in tests.
  final Opening? opening;

  @override
  ConsumerState<AuraApp> createState() => _AuraAppState();
}

class _AuraAppState extends ConsumerState<AuraApp> {
  late final GoRouter _router = buildRouter(
    initialLocation: widget.startAt,
    initialExtra: widget.startExtra,
  );
  late final Shutter? _opening = widget.opening?.shutter();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Sync runs for as long as the app does: as it opens, a few seconds
    // after each change, and on its own retries.
    ref.listenManual(syncControllerProvider, (_, _) {});
    // The home-screen widget follows the day's numbers.
    ref.listenManual(homeWidgetSyncProvider, (_, _) {});
    // Phones kill apps in the background, so sync never relies on it: it
    // catches up whenever the app comes back.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(syncControllerProvider.notifier).syncNow(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Titles are in the letters of whoever's here.
    final who = ref.watch(whoProvider);
    return MaterialApp.router(
      title: 'AURA FIT AI',
      debugShowCheckedModeBanner: false,
      theme: buildAuraTheme(tall: who == Who.jeet),
      // They change once, out of sight: Jeet brings the app down with them on.
      themeAnimationStyle: AnimationStyle.noAnimation,
      routerConfig: _router,
      // Josh and Jeet watch every touch, wherever it is, and one of them
      // brings the app in.
      builder: (context, app) => Titles(
        who: who,
        child: GazeArea(
          child: ShutterHost(
            first: _opening,
            child: app ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
