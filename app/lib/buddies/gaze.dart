import 'package:flutter/widgets.dart';

/// Where Josh and Jeet look: at your finger, or at whatever you just used.
/// Told by [GazeArea], which wraps the whole app.
class Gaze extends ChangeNotifier {
  Gaze._();

  static final Gaze now = Gaze._();

  /// The place on the screen, and how many seconds it stays interesting.
  Offset at = Offset.zero;
  double hold = 0;

  /// Goes up with every look, so a character can tell a new one.
  int looks = 0;

  void lookAt(Offset place, {double hold = 1.5}) {
    at = place;
    this.hold = hold;
    looks++;
    notifyListeners();
  }

  /// Looks at the middle of [context]'s widget.
  void lookAtWidget(BuildContext context, {double hold = 1.5}) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    lookAt(box.localToGlobal(box.size.center(Offset.zero)), hold: hold);
  }
}

/// Sends every touch on [child] to [Gaze], without getting in its way.
class GazeArea extends StatelessWidget {
  const GazeArea({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (e) => Gaze.now.lookAt(e.position, hold: 1.8),
    onPointerMove: (e) => Gaze.now.lookAt(e.position),
    child: child,
  );
}
