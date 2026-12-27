import 'dart:math' as math;

import 'dart:async';

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/nutrition/log_meal_screen.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/services/home_widget.dart';
import 'package:aurafit/services/step_counter.dart';
import 'package:clock/clock.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The four tabs, in the order the bar shows them.
enum AppTab {
  today('Today', AuraIcons.home),
  train('Train', AuraIcons.dumbbell),
  food('Food', AuraIcons.food),
  progress('Progress', AuraIcons.bars);

  const AppTab(this.label, this.icon);

  final String label;
  final AuraIcons icon;
}

/// Today, Train, Food and Progress, with the tab bar under them. Each tab
/// keeps its place while another one is open. Taps on the home-screen
/// widget land here: +250 ml adds water, Log food opens the logger.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  StreamSubscription<void>? _waiting;
  Timer? _goodbye;
  late final AppLifecycleListener _lifecycle;

  /// The other one of them, and what they carry, once the app is in and
  /// Josh or Jeet is only standing there.
  final Timer _rest = Timer(
    const Duration(seconds: 6),
    () => unawaited(BuddyArt.loadAll(gently: true)),
  );

  @override
  void initState() {
    super.initState();
    final widgets = ref.read(homeScreenWidgetProvider);
    _waiting = widgets.actionWaiting.listen((_) => unawaited(_takeAction()));
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_takeAction()));
    // A tap that opened the app.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_takeAction()),
    );
  }

  /// Day 60: Josh says goodbye as soon as nothing else is going on.
  void _sayGoodbye() {
    if (_goodbye?.isActive ?? false) return;
    _goodbye = Timer(const Duration(milliseconds: 900), () {
      if (!mounted || !ref.read(handoverDueProvider)) return;
      // Something's open over the tabs, or the app is still coming in.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      if (StageHand.isAway) return _sayGoodbye();
      unawaited(context.push(Routes.handover));
    });
  }

  @override
  void dispose() {
    _goodbye?.cancel();
    _rest.cancel();
    unawaited(_waiting?.cancel());
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _takeAction() async {
    if (!mounted) return;
    final action = await ref.read(homeScreenWidgetProvider).takeAction();
    if (action == null || !mounted) return;
    // Straight to what the widget asked for, past the opening.
    ref.read(openingSkipProvider.notifier).now();
    final now = clock.now();
    switch (action) {
      case WidgetAction.water:
        final undo = await ref
            .read(logRepositoryProvider)
            .addWater(day: diaryDay(now));
        if (!mounted) return;
        StageHand.feedWhenBack(drop: true);
        showUndo(context, undo);
      case WidgetAction.logFood:
        if (LogMealScreen.isOpen) return;
        unawaited(
          openMealLogger(
            context,
            LogMealArgs(day: diaryDay(now), meal: defaultMealForHour(now.hour)),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    // The phone's steps come in while the tabs are open.
    ref.watch(phoneStepsProvider);
    // Built again as whatever's over the tabs closes.
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    if (ref.watch(handoverDueProvider) && onTop) _sayGoodbye();
    return Scaffold(
      // The tabs scroll on under the bar, which floats over them.
      extendBody: true,
      body: shell,
      bottomNavigationBar: AuraTabBar(
        current: AppTab.values[shell.currentIndex],
        onSelect: (tab) {
          if (tab.index != shell.currentIndex) {
            // A haptic is a nicety: a phone without one just stays still.
            HapticFeedback.selectionClick().ignore();
          }
          // Tapping the open tab again takes it back to its top.
          shell.goBranch(
            tab.index,
            initialLocation: tab.index == shell.currentIndex,
          );
        },
      ),
    );
  }
}

/// The tabs' screens, one on show at a time. Each keeps its state, and the
/// one that opens fades and rises in.
class TabsContainer extends StatefulWidget {
  const TabsContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<TabsContainer> createState() => _TabsContainerState();
}

class _TabsContainerState extends State<TabsContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _rise = Tween(
    begin: const Offset(0, 0.02),
    end: Offset.zero,
  ).animate(_fade);

  @override
  void didUpdateWidget(TabsContainer old) {
    super.didUpdateWidget(old);
    if (old.currentIndex != widget.currentIndex && !motionOff(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: widget.currentIndex,
      children: [
        for (final (index, child) in widget.children.indexed)
          Offstage(
            offstage: index != widget.currentIndex,
            child: TickerMode(
              enabled: index == widget.currentIndex,
              // The same widgets for every tab, so none loses its state.
              child: FadeTransition(
                opacity: index == widget.currentIndex
                    ? _fade
                    : kAlwaysCompleteAnimation,
                child: SlideTransition(
                  position: index == widget.currentIndex
                      ? _rise
                      : const AlwaysStoppedAnimation(Offset.zero),
                  child: child,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The bar of tabs, floating over the page: a blue pill slides to the open
/// one. Hold the pill and drag it along the bar, and the tab it's let go on
/// opens.
class AuraTabBar extends StatefulWidget {
  const AuraTabBar({super.key, required this.current, required this.onSelect});

  final AppTab current;
  final ValueChanged<AppTab> onSelect;

  @override
  State<AuraTabBar> createState() => _AuraTabBarState();
}

class _AuraTabBarState extends State<AuraTabBar> {
  /// Where the finger is along the bar while the pill is dragged.
  double? _dragX;

  int _tabAt(double x, double width) =>
      (x / width).floor().clamp(0, AppTab.values.length - 1);

  /// The pill's left edge with the finger at [dragX]: centred on it, kept
  /// on the bar.
  double _pillLeft(double dragX, double width, double barWidth) =>
      (dragX - width / 2).clamp(0.0, barWidth - width);

  /// The tab the pill is over with the finger at [dragX].
  AppTab _tabUnder(double dragX, double width, double barWidth) =>
      AppTab.values[_tabAt(
        _pillLeft(dragX, width, barWidth) + width / 2,
        width,
      )];

  @override
  Widget build(BuildContext context) {
    final still = motionOff(context);
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return DecoratedBox(
      // The page fades out behind it.
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FFFFFF), AuraColors.white],
          stops: [0, 0.85],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 8, 14, math.max(18, inset + 8)),
        child: DecoratedBox(
          decoration: const ShapeDecoration(
            color: AuraColors.white,
            shape: StadiumBorder(),
            shadows: AuraShadows.bar,
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth / AppTab.values.length;
                // Progress is the widest label. Leave room for the curve
                // of the pill, then use the same size for all four names.
                final labelSize = AuraType.fit(
                  AppTab.progress.label,
                  (s) => AuraType.body(s, weight: FontWeight.w500, height: 1.2),
                  width: math.max(1.0, width - 18),
                  max: MediaQuery.textScalerOf(context).scale(12.5),
                );
                final dragX = _dragX;
                final barWidth = constraints.maxWidth;
                final left = dragX == null
                    ? widget.current.index * width
                    : _pillLeft(dragX, width, barWidth);
                // The tab under the pill: the open one, or the one it's over.
                final under = dragX == null
                    ? widget.current
                    : _tabUnder(dragX, width, barWidth);
                return GestureDetector(
                  // For a finger. A screen reader opens a tab by its name,
                  // and would take this for something to scroll.
                  excludeFromSemantics: true,
                  onHorizontalDragStart: (details) =>
                      setState(() => _dragX = details.localPosition.dx),
                  onHorizontalDragUpdate: (details) {
                    final before = _dragX == null
                        ? null
                        : _tabAt(_dragX!, width);
                    setState(() => _dragX = details.localPosition.dx);
                    if (before != _tabAt(_dragX!, width)) {
                      HapticFeedback.selectionClick().ignore();
                    }
                  },
                  onHorizontalDragEnd: (_) {
                    // Where the finger let go, not the last frame drawn.
                    final x = _dragX;
                    setState(() => _dragX = null);
                    if (x == null) return;
                    final target = _tabUnder(x, width, barWidth);
                    if (target != widget.current) widget.onSelect(target);
                  },
                  onHorizontalDragCancel: () => setState(() => _dragX = null),
                  child: Stack(
                    children: [
                      AnimatedPositioned(
                        // Under the finger while dragged; a springy slide
                        // after.
                        duration: still || dragX != null
                            ? Duration.zero
                            : const Duration(milliseconds: 460),
                        curve: AuraCurves.spring,
                        left: left,
                        width: width,
                        top: 0,
                        bottom: 0,
                        child: AnimatedScale(
                          scale: dragX == null ? 1 : 1.05,
                          duration: const Duration(milliseconds: 150),
                          child: DecoratedBox(
                            decoration: ShapeDecoration(
                              color: AuraColors.volt,
                              shape: labelSize > 12.5 || width < 76
                                  ? const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.all(
                                        Radius.circular(22),
                                      ),
                                    )
                                  : const StadiumBorder(),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final tab in AppTab.values)
                            Expanded(
                              child: _TabButton(
                                tab: tab,
                                labelSize: labelSize,
                                selected: tab == under,
                                onTap: () => widget.onSelect(tab),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.labelSize,
    required this.selected,
    required this.onTap,
  });

  final AppTab tab;
  final double labelSize;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: tab.label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: 60 + math.max(0.0, labelSize - 12.5) * 1.2,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            // 0 to 1 as the tab opens: the colour turns white and the icon
            // gives a little hop.
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: selected ? 1 : 0),
              duration: motionOff(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 320),
              curve: Curves.easeOut,
              builder: (context, t, _) {
                final fg = Color.lerp(AuraColors.soft, AuraColors.white, t)!;
                final hop = selected ? math.sin(t * math.pi) : 0.0;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Transform.translate(
                      offset: Offset(0, -5 * hop),
                      child: Transform.scale(
                        scale: 1 + 0.18 * hop,
                        child: AuraIcon(tab.icon, color: fg),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tab.label,
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: AuraType.body(
                        labelSize,
                        weight: FontWeight.w500,
                        height: 1.2,
                        color: fg,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
