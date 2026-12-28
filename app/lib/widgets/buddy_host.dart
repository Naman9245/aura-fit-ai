import 'dart:async';
import 'dart:math' as math;

import 'package:aurafit/buddies/gaze.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stage.dart';
import 'package:aurafit/buddies/stages.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/says.dart';
import 'package:flutter/material.dart';

/// A widget with Josh or Jeet in it, as [StageHand] knows it.
abstract interface class StageGuest {
  BuddyStage get stage;

  /// Whether its screen is the one on show.
  bool get shown;

  /// The screen's own, not a sheet's: he steps aside for a sheet that has
  /// him too.
  bool get stepsAside;

  /// In if he should be here, out if he shouldn't.
  void settle();

  /// Where his mouth is on the screen. Null once he's gone from it.
  Offset? get mouth;
}

/// Knows which Josh or Jeet is on the screen, so whatever's logged can fly
/// to his mouth, and he can step aside while a sheet has him instead.
abstract final class StageHand {
  static final List<StageGuest> _hosts = [];
  static int _away = 0;

  /// Whether a sheet has him.
  static bool get isAway => _away > 0;

  static void join(StageGuest guest) => _hosts.add(guest);
  static void quit(StageGuest guest) => _hosts.remove(guest);

  static StageGuest? get _here {
    if (_away > 0) return null;
    for (final host in _hosts.reversed) {
      if (host.shown && host.stepsAside && host.stage.isUp) return host;
    }
    return null;
  }

  /// He steps aside: a sheet or a page has its own.
  static void leave() {
    _away++;
    for (final host in [..._hosts]) {
      if (host.stepsAside) host.settle();
    }
  }

  static void comeBack() {
    _away = math.max(0, _away - 1);
    for (final host in [..._hosts]) {
      if (host.stepsAside) host.settle();
    }
  }

  /// He jumps for joy.
  static void cheer() {
    switch (_here?.stage) {
      case final StandStage s:
        s.cheer();
      case final LedgeStage s:
        s.cheer();
      case final SoloStage s:
        s.cheer();
      default:
    }
  }

  /// A bite flies from [from] to his mouth. He watches it come, and eats
  /// it. A [drop] of water does the same.
  static void feed(BuildContext context, {Rect? from, bool drop = false}) {
    final host = _here;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (host == null || overlay == null || motionOff(context)) return;
    final start = from ?? rectOf(context);
    if (start == null) return;
    final mouth = host.mouth;
    final screen = MediaQuery.sizeOf(context);
    if (mouth == null || mouth.dy < 40 || mouth.dy > screen.height - 90) {
      return;
    }
    host.stage
      ..mood(Mouth.big, 1.2)
      ..buddy.squash(1.5);
    // A swipe or the next page can take him away while it flies: then it goes
    // on to where it last saw him.
    var last = mouth;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _Bite(
        from: start.center,
        to: () => last = host.mouth ?? last,
        drop: drop,
        onDone: () {
          entry
            ..remove()
            ..dispose();
          switch (_hosts.contains(host) ? host.stage : null) {
            case final StandStage s:
              s.gulp();
            case final LedgeStage s:
              s.gulp();
            default:
          }
        },
      ),
    );
    overlay.insert(entry);
  }

  static ({Offset? from, bool drop})? _waiting;

  /// Like [feed], as soon as he's back: for something logged on a page or a
  /// sheet that has just closed. It comes from [from], or from below.
  static void feedWhenBack({Offset? from, bool drop = false}) =>
      _waiting = (from: from, drop: drop);

  /// Gives him what's waiting, now that he's here.
  static void serve(BuildContext context) {
    final waiting = _waiting;
    if (waiting == null) return;
    _waiting = null;
    final screen = MediaQuery.sizeOf(context);
    final from = waiting.from ?? Offset(screen.width / 2, screen.height * 0.8);
    feed(
      context,
      from: Rect.fromCenter(center: from, width: 1, height: 1),
      drop: waiting.drop,
    );
  }

  /// Where [context]'s widget is on the screen.
  static Rect? rectOf(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

class _Bite extends StatefulWidget {
  const _Bite({
    required this.from,
    required this.to,
    required this.drop,
    required this.onDone,
  });

  final Offset from;
  final Offset Function() to;
  final bool drop;
  final VoidCallback onDone;

  @override
  State<_Bite> createState() => _BiteState();
}

class _BiteState extends State<_Bite> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 430),
  )..addListener(_watch);

  @override
  void initState() {
    super.initState();
    _t.forward().whenCompleteOrCancel(widget.onDone);
  }

  Offset get _at {
    final t = Curves.easeInOutCubic.transform(_t.value);
    final p = Offset.lerp(widget.from, widget.to(), t)!;
    return p - Offset(0, math.sin(math.pi * t) * 84);
  }

  void _watch() => Gaze.now.lookAt(_at, hold: 0.26);

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _t,
      builder: (context, child) {
        final at = _at;
        return Stack(
          children: [
            Positioned(
              left: at.dx - 9,
              top: at.dy - 9,
              child: Transform.scale(scale: 1.5 - 0.8 * _t.value, child: child),
            ),
          ],
        );
      },
      child: Transform.rotate(
        angle: widget.drop ? math.pi * 0.75 : 0,
        child: Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: widget.drop ? AuraColors.volt : AuraColors.white,
            border: Border.all(
              color: AuraColors.volt,
              width: widget.drop ? 0 : 5,
            ),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(9),
              topRight: const Radius.circular(9),
              bottomRight: const Radius.circular(9),
              bottomLeft: Radius.circular(widget.drop ? 0 : 9),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Josh or Jeet somewhere on a screen, with what he says beside him. He
/// comes in when the screen shows, and steps aside for a sheet that has
/// him too.
class BuddyHost extends StatefulWidget {
  const BuddyHost({
    super.key,
    required this.who,
    required this.stage,
    this.at = 0.5,
    this.says,
    this.bubbleColor = AuraColors.ice,
    this.keepSpeechInside = false,
    this.main = true,
    this.shy = false,
    this.wait = const Duration(milliseconds: 150),
  });

  final Who who;

  /// Makes his stage: [StandStage], [LedgeStage] or [SoloStage].
  final BuddyStage Function(Who who) stage;

  /// How far along he is, from 0 to 1.
  final double at;

  /// What he says, once he's arrived. Null: nothing.
  final String? says;
  final Color bubbleColor;

  /// On Food the day switch sits directly above his ledge.
  final bool keepSpeechInside;

  /// The screen's own, not a sheet's.
  final bool main;

  /// He shuts his eyes, for as long as it's true.
  final bool shy;

  /// How long after the screen shows he comes in.
  final Duration wait;

  @override
  State<BuddyHost> createState() => _BuddyHostState();
}

class _BuddyHostState extends State<BuddyHost> implements StageGuest {
  @override
  late BuddyStage stage = _make();
  @override
  bool shown = false;
  @override
  bool get stepsAside => widget.main;
  bool _talks = false;
  Timer? _arrive;
  Timer? _talk;

  BuddyStage _make() => widget.stage(widget.who)..at = widget.at;

  @override
  void initState() {
    super.initState();
    StageHand.join(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = TickerMode.valuesOf(context).enabled;
    if (now == shown) return;
    shown = now;
    _settle(building: true);
  }

  @override
  void didUpdateWidget(BuddyHost old) {
    super.didUpdateWidget(old);
    if (old.who != widget.who) {
      final before = stage;
      stage = _make();
      WidgetsBinding.instance.addPostFrameCallback((_) => before.dispose());
      _talks = false;
      _settle(building: true);
      return;
    }
    if (old.at != widget.at) {
      switch (stage) {
        case final StandStage s:
          s.to(widget.at);
        case final LedgeStage s:
          s.to(widget.at);
        default:
          stage.at = widget.at;
      }
    }
    if (old.shy != widget.shy) {
      widget.shy ? stage.buddy.close() : stage.buddy.open();
      stage.wake();
    }
  }

  @override
  void settle() => _settle();

  // [building] when it's about to build anyway.
  void _settle({bool building = false}) {
    _arrive?.cancel();
    _talk?.cancel();
    void talks(bool now) {
      if (_talks == now) return;
      building ? _talks = now : setState(() => _talks = now);
    }

    final here = shown && (!widget.main || !StageHand.isAway);
    if (!here) {
      if (shown) {
        stage.down();
      } else {
        // Nobody's looking: he's just gone.
        stage
          ..isUp = false
          ..play.stop();
      }
      talks(false);
      return;
    }
    if (motionOff(context)) {
      stage.up();
      talks(true);
      return;
    }
    _arrive = Timer(widget.wait, () {
      if (!mounted) return;
      stage.up();
      _talk = Timer(const Duration(milliseconds: 620), () {
        if (!mounted) return;
        setState(() => _talks = true);
        if (widget.main) StageHand.serve(context);
      });
    });
  }

  @override
  Offset? get mouth {
    if (!mounted) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(stage.mouthAt);
  }

  void _poke() {
    switch (stage) {
      case final StandStage s:
        s.cheer();
      case final LedgeStage s:
        s.cheer();
      case final SoloStage s:
        s.poke();
      default:
    }
  }

  @override
  void dispose() {
    StageHand.quit(this);
    _arrive?.cancel();
    _talk?.cancel();
    stage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final says = widget.says;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        if (size != stage.size && size.isFinite) stage.resized(size);
        final x = stage.x;
        final (reach, bottom, widest) = switch (stage) {
          StandStage(:final ppm) => (
            ppm * (widget.who == Who.josh ? 0.62 : 0.54),
            ppm * 0.52,
            150.0,
          ),
          LedgeStage(:final ppm) => (
            ppm * (widget.who == Who.josh ? 0.47 : 0.34),
            ppm * 0.27,
            138.0,
          ),
          _ => (size.height * 0.42, size.height * 0.5, 138.0),
        };
        final narrow = stage is StandStage && size.width < 280;
        final tapRadius = says == null || reach >= 60 ? 60.0 : reach;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: StageView(stage: stage)),
            Positioned(
              left: x - tapRadius,
              width: 2 * tapRadius,
              top: 0,
              bottom: 0,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: _poke,
              ),
            ),
            if (says != null && _talks)
              SaysBeside(
                key: const ValueKey('says'),
                text: says,
                x: x,
                reach: reach,
                bottom: narrow ? bottom + 12 : bottom,
                width: size.width,
                maxWidth: widest,
                // The calorie track has 22 points of padding on both sides.
                spare: widget.keepSpeechInside ? 0 : (narrow ? 20 : 12),
                onLeft: narrow ? x >= size.width / 2 : null,
                highest: widget.keepSpeechInside ? size.height - 4 : null,
                color: widget.bubbleColor,
              ),
          ],
        );
      },
    );
  }
}
