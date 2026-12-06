import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/widgets/josh.dart';
import 'package:aurafit/widgets/josh_clips.dart';
import 'package:aurafit/widgets/josh_player.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The first thing a new person sees: Josh, big and in 3D, says hello and
/// shows what AURA does, a move and a line of his on every screen, then
/// hands over to the onboarding questions.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, this.replay = false});

  /// Opened again from the account sheet: the last button goes back there
  /// instead of on to onboarding.
  final bool replay;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

/// One screen of the intro.
class _Screen {
  const _Screen({
    required this.colour,
    required this.move,
    required this.headline,
    required this.body,
    required this.line,
  });

  /// The colour Josh stands in, and the first line of the headline.
  final Color colour;
  final JoshHero move;

  /// Two lines, each on its own label.
  final (String, String) headline;
  final String body;

  /// What Josh says.
  final String line;
}

const _screens = [
  _Screen(
    colour: AuraColors.sky,
    move: JoshHero.dance,
    headline: ('NAMASTE!', 'I\'M JOSH.'),
    body:
        'Your trainer, in your pocket. I plan your workouts, keep count of '
        'your food, and get stronger every day you stick with me.',
    line: 'Move a little. Smile a lot.',
  ),
  _Screen(
    colour: AuraColors.lilacLight,
    move: JoshHero.happy,
    headline: ('I BUILD', 'YOUR PLAN'),
    body:
        'Gym, dumbbells at home, or no equipment at all. Two days a week or '
        'six. Tell me once and I plan every week.',
    line: 'Tiny wins still count.',
  ),
  _Screen(
    colour: AuraColors.mint,
    move: JoshHero.punch,
    headline: ('I COACH', 'EVERY SET'),
    body:
        'Sets, reps and rest, with last time\'s numbers ready. Beat them, and '
        'next time I\'ll ask for a little more.',
    line: 'Throw your best at today.',
  ),
  _Screen(
    colour: AuraColors.yellow,
    move: JoshHero.jump,
    headline: ('EAT LIKE', 'YOU TRAIN'),
    body:
        'Dal, paneer, eggs, roti: I know Indian food by the katori, and I '
        'tell you what to eat before and after the gym.',
    line: 'Fuel up. Show up.',
  ),
  _Screen(
    colour: AuraColors.accent,
    move: JoshHero.motivated,
    headline: ('WE\'LL DO THIS', 'TOGETHER.'),
    body:
        'You don\'t have to figure it out alone. A few quick questions '
        'first.',
    line: 'Day one starts now.',
  ),
];

class _IntroScreenState extends State<IntroScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    // His resting poses, so he's there the moment each screen shows.
    JoshFrames.warm([for (final s in _screens) heroClip(s.move)]);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _start() {
    if (widget.replay && context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.onboarding);
    }
  }

  List<Widget> _actions(int page) {
    final last = page == _screens.length - 1;
    return [
      if (page == 0)
        _Button.filled('Hi Josh', onPressed: () => _goTo(1))
      else ...[
        _Button.outlined('Back', onPressed: () => _goTo(page - 1)),
        last
            ? _Button.filled('Let\'s go', onPressed: _start)
            : _Button.filled('Next', onPressed: () => _goTo(page + 1)),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final count = _screens.length;
    final last = _page == count - 1;
    return Scaffold(
      backgroundColor: AuraColors.black,
      body: Stack(
        children: [
          PageView(
            controller: _pages,
            onPageChanged: (page) => setState(() => _page = page),
            children: [
              for (final (i, screen) in _screens.indexed)
                _Page(screen: screen, actions: _actions(i)),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 12, 16, 0),
              // As tall as the Skip button, so the dots stay put without it.
              child: SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Semantics(
                      label: 'Screen ${_page + 1} of $count',
                      child: ExcludeSemantics(
                        child: Row(
                          children: [
                            for (var i = 0; i < count; i++)
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                margin: const EdgeInsets.only(right: 6),
                                width: i == _page ? 28 : 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(4),
                                  color: i == _page
                                      ? _screens[_page].colour
                                      : AuraColors.paper.withValues(alpha: 0.3),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (!last)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: AuraColors.paper,
                        ),
                        onPressed: () => _goTo(count - 1),
                        child: const Text('Skip'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One screen: the headline on two labels and a line or two at the top;
/// Josh, big, standing in a block of colour, saying his line; the buttons
/// at the bottom within thumb reach.
class _Page extends StatelessWidget {
  const _Page({required this.screen, required this.actions});

  final _Screen screen;
  final List<Widget> actions;

  static const _buttons = 56.0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final clip = heroClip(screen.move);
    final padding = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final joshHeight = (box.maxHeight * 0.44).clamp(150.0, 420.0);
        final joshWidth = joshHeight * clip.width / clip.height;
        final joshBottom = padding.bottom + 20 + _buttons + 12;
        // The colour starts halfway up him, so he stands in it.
        final colourTop = box.maxHeight - joshBottom - joshHeight * 0.5;
        return Stack(
          children: [
            Positioned(
              left: -box.maxWidth * 0.3,
              right: -box.maxWidth * 0.3,
              top: colourTop,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: screen.colour,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.elliptical(box.maxWidth * 0.8, 90),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 64, 28, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Headline(
                              lines: screen.headline,
                              colour: screen.colour,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              screen.body,
                              style: text.bodyLarge?.copyWith(
                                color: AuraColors.paper,
                                fontSize: 17,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _Bubble(line: screen.line),
                    Center(
                      child: Semantics(
                        container: true,
                        image: true,
                        label: joshHeroLabel(screen.move),
                        child: ExcludeSemantics(
                          child: JoshClipView(
                            clip: clip,
                            size: Size(joshWidth, joshHeight),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: _buttons,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, action) in actions.indexed) ...[
                            if (i > 0) const SizedBox(width: 8),
                            i == actions.length - 1
                                ? Expanded(child: action)
                                : action,
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The headline, a line on each of two tilted labels: the first in the
/// screen's colour, the second in cream.
class _Headline extends StatelessWidget {
  const _Headline({required this.lines, required this.colour});

  final (String, String) lines;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    Widget label(String line, Color background, double turn) =>
        Transform.rotate(
          angle: turn,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              line,
              style: AuraType.display(44, color: AuraColors.ink),
            ),
          ),
        );
    return Semantics(
      header: true,
      label: '${lines.$1} ${lines.$2}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label(lines.$1, colour, -0.035),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 18),
              child: label(lines.$2, AuraColors.paper, 0.025),
            ),
          ],
        ),
      ),
    );
  }
}

/// Josh's line, in a speech bubble pointing down at him.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.line});

  final String line;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: AuraColors.paper,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            line,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall?.copyWith(
              color: AuraColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        CustomPaint(size: const Size(18, 9), painter: _TailPainter()),
      ],
    );
  }
}

class _TailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close(),
    Paint()..color = AuraColors.paper,
  );

  @override
  bool shouldRepaint(_TailPainter old) => false;
}

/// A pill button in the intro's style: dark, on Josh's colour.
class _Button extends StatelessWidget {
  const _Button.filled(this.label, {required this.onPressed})
    : outlined = false;

  const _Button.outlined(this.label, {required this.onPressed})
    : outlined = true;

  final String label;
  final VoidCallback onPressed;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    const shape = StadiumBorder();
    const size = Size(0, 56);
    final textStyle = Theme.of(context).textTheme.titleMedium
        ?.copyWith(fontWeight: FontWeight.w700);
    if (outlined) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: size,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: shape,
          foregroundColor: AuraColors.ink,
          backgroundColor: Colors.transparent,
          side: const BorderSide(color: AuraColors.ink, width: 2),
          textStyle: textStyle,
        ),
        onPressed: onPressed,
        child: Text(label),
      );
    }
    return FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: size,
        shape: shape,
        backgroundColor: AuraColors.ink,
        foregroundColor: AuraColors.paper,
        textStyle: textStyle,
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}
