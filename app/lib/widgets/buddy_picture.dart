import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:flutter/widgets.dart';

/// Josh or Jeet standing still, from his chest up: a small picture of him
/// on a card. It's drawn once.
class BuddyPicture extends StatefulWidget {
  const BuddyPicture({super.key, required this.who, this.from = 0.86});

  final Who who;

  /// How far up him the picture starts, in metres.
  final double from;

  @override
  State<BuddyPicture> createState() => _BuddyPictureState();
}

class _BuddyPictureState extends State<BuddyPicture> {
  final _brush = BuddyBrush();
  late final Buddy _buddy = Buddy(widget.who)
    ..eyes(Eyes.happy)
    ..noShadow = true
    ..snap()
    ..frozen = true;

  @override
  void initState() {
    super.initState();
    if (BuddyArt.ready == null) {
      BuddyArt.load().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _brush.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _PicturePainter(
            _buddy,
            _brush,
            widget.from,
            MediaQuery.devicePixelRatioOf(context),
            ready: BuddyArt.ready != null,
          ),
        ),
      ),
    ),
  );
}

class _PicturePainter extends CustomPainter {
  const _PicturePainter(
    this.buddy,
    this.brush,
    this.from,
    this.pixels, {
    required this.ready,
  });

  final Buddy buddy;
  final BuddyBrush brush;
  final double from;
  final double pixels;
  final bool ready;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final ppm = size.height / (buddy.shape.top - from);
    brush.draw(
      canvas,
      buddy..pack(),
      Lens(
        ox: size.width / 2,
        oy: size.height + from * ppm,
        ppm: ppm,
        shadow: 0,
      ),
      area: Offset.zero & size,
      pixels: pixels,
    );
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.buddy != buddy || old.pixels != pixels || old.ready != ready;
}
