import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The app's own icons: single round strokes on a 24 by 24 grid, drawn for
/// the new look so they match its letters.
enum AuraIcons {
  home('M4 11.5 12 5l8 6.5V19a1 1 0 0 1-1 1h-4.5v-5h-5v5H5a1 1 0 0 1-1-1Z'),
  dumbbell('M3 10v4M6.5 7.5v9M17.5 7.5v9M21 10v4M6.5 12h11'),
  food(
    'M7 4v16M4.5 4v4a2.5 2.5 0 0 0 5 0V4M17 20v-6.5M17 13.5h-2.6c0-5 1-8.2 '
    '2.6-9.5Z',
  ),
  bars('M5.5 20v-6M12 20V4.5M18.5 20v-9.5'),
  plus('M12 5v14M5 12h14'),
  minus('M5 12h14'),
  search('M10.5 17a6.5 6.5 0 1 0 0-13 6.5 6.5 0 0 0 0 13ZM15.3 15.3 20 20'),
  mic(
    'M6.5 11.5a5.5 5.5 0 0 0 11 0M12 17v3M12 4a2.5 2.5 0 0 0-2.5 2.5v5a2.5 '
    '2.5 0 0 0 5 0v-5A2.5 2.5 0 0 0 12 4Z',
  ),
  check('M5 12.5l5 5 9-10'),
  back('M19 12H5M5 12l6-6M5 12l6 6'),
  right('M9 5.5l6.5 6.5L9 18.5'),
  left('M15 5.5 8.5 12l6.5 6.5'),
  up('M5.5 15 12 8.5l6.5 6.5'),
  down('M5.5 9l6.5 6.5L18.5 9'),
  close('M6 6l12 12M18 6 6 18'),
  drop('M12 4c3.6 4.2 5.5 7 5.5 9.8a5.5 5.5 0 0 1-11 0C6.5 11 8.4 8.2 12 4Z'),
  shoe(
    'M3.5 16.5V9l3 1.8c1.4.8 2.8.3 3.6-1.2l.4-.8 3.2 3.4 5 1.5c1.1.3 1.8 '
    '1.2 1.8 2.3v.5A1.5 1.5 0 0 1 19 18H5a1.5 1.5 0 0 1-1.5-1.5ZM12.6 '
    '11l-1.2 1.2M14.8 12.9l-1 1.2',
  ),
  scale(
    'M6 4.5h12A1.5 1.5 0 0 1 19.5 6v12a1.5 1.5 0 0 1-1.5 1.5H6A1.5 1.5 0 0 '
    '1 4.5 18V6A1.5 1.5 0 0 1 6 4.5ZM8 9.5a5.6 5.6 0 0 1 8 0L14 12h-4Z',
  ),
  bookmark('M7 4.5h10V20l-5-3.8L7 20Z'),
  pencil(
    'M5 19l1-4 9.5-9.5a1.8 1.8 0 0 1 2.5 0l.5.5a1.8 1.8 0 0 1 0 2.5L9 18Z',
  ),
  user(
    'M5 19.7c.8-3.4 3.6-5.2 7-5.2s6.2 1.8 7 5.2M12 11.5a3.6 3.6 0 1 0 0-7.2 '
    '3.6 3.6 0 0 0 0 7.2Z',
  ),
  moon('M19.5 14.2A7.8 7.8 0 1 1 9.8 4.5a6.86 6.86 0 0 0 9.7 9.7Z'),
  shield('M12 4l7 2.5v5c0 4.3-2.9 7.3-7 8.5-4.1-1.2-7-4.2-7-8.5v-5Z'),
  egg(
    'M12 4.5c3.2 0 5.7 4.5 5.7 8.6a5.7 5.9 0 0 1-11.4 0c0-4.1 2.5-8.6 '
    '5.7-8.6Z',
  ),

  /// The ways an egg is made: cut in half, folded, in a bowl, in a pan, and
  /// sunny side up.
  eggCut(
    'M12 4.5c3.2 0 5.7 4.5 5.7 8.6a5.7 5.9 0 0 1-11.4 0c0-4.1 2.5-8.6 '
    '5.7-8.6ZM12 16.1a2.7 2.7 0 1 0 0-5.4 2.7 2.7 0 0 0 0 5.4Z',
  ),
  omelette(
    'M3.5 14.5C3.5 9.5 7.3 6 12 6s8.5 3.5 8.5 8.5a3 3 0 0 1-3 3h-11a3 3 0 0 '
    '1-3-3ZM8.5 12.3v.1M12.4 9.8v.1M15.8 12.6v.1M12 14.2v.1',
  ),
  eggCurry(
    'M4 11.5h16a8 8 0 0 1-5 7.4V20H9v-1.1a8 8 0 0 1-5-7.4ZM6.4 11.5a2.8 3.9 '
    '0 0 1 5.6 0M12 11.5a2.8 3.9 0 0 1 5.6 0',
  ),
  scramble(
    'M3.5 11.5h13v2a4.5 4.5 0 0 1-4.5 4.5H8a4.5 4.5 0 0 1-4.5-4.5ZM16.5 '
    '12.8h4.3M5.6 8.6c-.2-1.700 2-2.300 2.800-1 .6-1.900 3.300-1.900 3.700.1 '
    '1.200-1 3-.2 2.700 1.300',
  ),
  eggFried(
    'M12 4.800c2.300-.6 3.900.900 5 2.500 1.400 1.900 2.900 3.300 2.200 5.800-.6 '
    '2.200-2.600 2.400-4 3.800-1.300 1.300-2.500 2.600-4.700 2-2.200-.5-2.600-2.300'
    '-3.900-3.700-1.300-1.400-2.600-2.700-1.900-4.800.6-1.900 2.500-2 3.700-3.200 '
    '1.200-1 1.800-1.900 3.600-2.400ZM12 14.700a2.700 2.700 0 1 0 0-5.400 2.700 '
    '2.700 0 0 0 0 5.400Z',
  ),
  bowl(
    'M9.3 8.5c0-1.5 1.3-1.5 1.3-3M13.4 8.5c0-1.5 1.3-1.5 1.3-3M4 11.5h16a8 8 '
    '0 0 1-5 7.4V20H9v-1.1a8 8 0 0 1-5-7.4Z',
  ),
  cookie(
    'M12 19.5a7.5 7.5 0 1 0 0-15 7.5 7.5 0 0 0 0 15ZM9.5 9.8v.1M13.8 8.9v.1'
    'M14.5 13.4v.1M10.3 14.2v.1',
  ),
  toast(
    'M7.8 5h8.4a3 3 0 0 1 1.6 5.5V18a1 1 0 0 1-1 1H7.2a1 1 0 0 1-1-1v-7.5A3 3 '
    '0 0 1 7.8 5ZM10 13.5l3.5-3.5M12.5 15.5l1.5-1.5',
  ),
  apple(
    'M12 8.3c-1.7-1.6-6-1.4-6 3.6 0 4 2.6 7.6 4.5 7.6.7 0 .9-.4 1.5-.4s.8.4 '
    '1.5.4c1.9 0 4.5-3.6 4.5-7.6 0-5-4.3-5.2-6-3.6ZM12 8.3c0-2.3 1-3.8 '
    '2.8-4.5',
  ),
  cup('M6 5h12l-1.3 14.5H7.3ZM6.7 11h10.6'),
  mug(
    'M5 7h11v9.5a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3ZM16 9.5h1.6a2.4 2.4 0 0 1 '
    '0 4.8H16',
  ),
  bottle(
    'M10 3.5h4M10.5 3.5v3c0 1-2.5 1.8-2.5 4V19a1.5 1.5 0 0 0 1.5 1.5h5A1.5 '
    '1.5 0 0 0 16 19v-8.5c0-2.2-2.5-3-2.5-4v-3M8 13h8',
  ),
  sliders(
    'M5 8h7.8M17.2 8H19M12.8 8a2.2 2.2 0 1 0 4.4 0 2.2 2.2 0 0 0-4.4 0ZM5 '
    '16h1.8M11.2 16H19M6.8 16a2.2 2.2 0 1 0 4.4 0 2.2 2.2 0 0 0-4.4 0Z',
  ),
  spark(
    'M11 4.5l1.7 4.8 4.8 1.7-4.8 1.7L11 17.5l-1.7-4.8L4.5 11l4.8-1.7ZM18.5 '
    '16v4M16.5 18h4',
  ),
  bolt('M13 3.5l-7.5 10H11l-1 7 7.5-10H12Z'),
  trash('M5 7h14M10 7V4.8h4V7M7 7l.8 12.2h8.4L17 7'),
  download('M12 4.5v10M8 11l4 4 4-4M5 19.5h14'),
  upload('M12 15V5M8 8.5l4-4 4 4M5 19.5h14'),
  sync(
    'M19 8.5a7.7 7.7 0 0 0-13.7.5M5 5v4h4M5 15.5a7.7 7.7 0 0 0 13.7-.5M19 '
    '19v-4h-4',
  ),
  exit(
    'M10 5H6.5A1.5 1.5 0 0 0 5 6.5v11A1.5 1.5 0 0 0 6.5 19H10M14.5 8.5 18 '
    '12l-3.5 3.5M18 12h-8',
  ),
  flame(
    'M12 4c.5 3-3.8 5-3.8 9.2a4.9 4.9 0 0 0 9.8.2c0-2.4-1.4-3.8-2-5.2-.7.9'
    '-1.2 1.4-2 1.7.3-2.1-.4-4.3-2-5.9Z',
  ),

  /// The same flame, burning.
  flameLit(
    'M12 4c.5 3-3.8 5-3.8 9.2a4.9 4.9 0 0 0 9.8.2c0-2.4-1.4-3.8-2-5.2-.7.9'
    '-1.2 1.4-2 1.7.3-2.1-.4-4.3-2-5.9Z',
    filled: true,
  ),
  target('M12 4a8 8 0 1 0 8 8M12 8.5a3.5 3.5 0 1 0 3.5 3.5M12 12l7-7M16 5h3v3'),
  info('M12 19.5a7.5 7.5 0 1 0 0-15 7.5 7.5 0 0 0 0 15ZM12 11.3v4.4M12 8.3v.1'),
  clock('M12 19.5a7.5 7.5 0 1 0 0-15 7.5 7.5 0 0 0 0 15ZM12 7.8V12l2.8 1.8'),
  eye(
    'M3.5 12c2-3.7 5-5.6 8.5-5.6s6.5 1.9 8.5 5.6c-2 3.7-5 5.6-8.5 5.6S5.5 '
    '15.7 3.5 12ZM12 14.6a2.6 2.6 0 1 0 0-5.2 2.6 2.6 0 0 0 0 5.2Z',
  ),
  eyeOff(
    'M6.2 8.2C5.1 9.2 4.2 10.5 3.5 12c2 3.7 5 5.6 8.5 5.6 1.3 0 2.5-.3 '
    '3.6-.8M10 6.600c.7-.1 1.3-.2 2-.2 3.5 0 6.5 1.9 8.5 5.6-.6 '
    '1.1-1.3 2-2.1 2.800M4.5 4.500l15 15',
  ),
  swap(
    'M5 8.500h13M14.5 5 18 8.5 14.5 12M19 15.500H6M9.5 12 6 15.5 '
    '9.5 19',
  ),
  grip('M5 9h14M5 15h14'),
  play('M8 5.5v13l11-6.5Z', filled: true),
  keypad(
    'M7 6.5h.01M12 6.5h.01M17 6.5h.01M7 12h.01M12 12h.01M17 12h.01M7 17.5h'
    '.01M12 17.5h.01M17 17.5h.01',
    stroke: 3.4,
  );

  const AuraIcons(this.data, {this.filled = false, this.stroke = 2});

  /// The strokes, in SVG's path language.
  final String data;
  final bool filled;
  final double stroke;

  static final Map<AuraIcons, Path> _paths = {};

  Path get path => _paths[this] ??= parseSvgPath(data);
}

/// One of the app's icons, in the colour and size the icon theme gives.
class AuraIcon extends StatelessWidget {
  const AuraIcon(this.icon, {super.key, this.size, this.color});

  final AuraIcons icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final size = this.size ?? theme.size ?? 24;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _IconPainter(
            icon,
            color ?? theme.color ?? const Color(0xFF0628FD),
          ),
        ),
      ),
    );
  }
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.color);

  final AuraIcons icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = icon.filled ? 1 : icon.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..save()
      ..scale(size.width / 24);
    if (icon.filled) {
      canvas.drawPath(icon.path, Paint()..color = color);
    }
    canvas
      ..drawPath(icon.path, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.icon != icon || old.color != color;
}

/// A [Path] from the part of SVG's path language the icons use.
Path parseSvgPath(String data) {
  final path = Path();
  final tokens = RegExp(r'[a-zA-Z]|-?(?:\d+\.\d*|\.\d+|\d+)')
      .allMatches(data)
      .map((m) => m[0]!)
      .toList();
  var at = 0;
  var command = 'M';
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  // The last curve's second handle, for smooth curves.
  double? handleX, handleY;

  double next() => double.parse(tokens[at++]);

  while (at < tokens.length) {
    if (RegExp('[a-zA-Z]').hasMatch(tokens[at])) command = tokens[at++];
    final own = command == command.toLowerCase();
    final dx = own ? x : 0.0;
    final dy = own ? y : 0.0;
    var curved = false;
    switch (command.toUpperCase()) {
      case 'M':
        x = dx + next();
        y = dy + next();
        path.moveTo(x, y);
        startX = x;
        startY = y;
        // More pairs after a move are lines.
        command = own ? 'l' : 'L';
      case 'L':
        x = dx + next();
        y = dy + next();
        path.lineTo(x, y);
      case 'H':
        x = dx + next();
        path.lineTo(x, y);
      case 'V':
        y = dy + next();
        path.lineTo(x, y);
      case 'C' || 'S':
        final smooth = command.toUpperCase() == 'S';
        final x1 = smooth ? 2 * x - (handleX ?? x) : dx + next();
        final y1 = smooth ? 2 * y - (handleY ?? y) : dy + next();
        final x2 = dx + next();
        final y2 = dy + next();
        x = dx + next();
        y = dy + next();
        path.cubicTo(x1, y1, x2, y2, x, y);
        handleX = x2;
        handleY = y2;
        curved = true;
      case 'A':
        final rx = next();
        final ry = next();
        final turn = next();
        final large = next() != 0;
        final sweep = next() != 0;
        x = dx + next();
        y = dy + next();
        path.arcToPoint(
          Offset(x, y),
          radius: Radius.elliptical(rx, ry),
          rotation: turn * math.pi / 180,
          largeArc: large,
          clockwise: sweep,
        );
      case 'Z':
        path.close();
        x = startX;
        y = startY;
      default:
        throw FormatException('Unknown path command', data);
    }
    if (!curved) handleX = handleY = null;
  }
  return path;
}
