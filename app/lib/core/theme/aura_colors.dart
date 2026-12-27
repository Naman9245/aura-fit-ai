import 'package:flutter/painting.dart';

/// The new look: white, with electric blue for what you tap, what you've
/// picked and the numbers that matter, and pale ice for the cards. Josh and
/// Jeet are the only other blue things on a screen.
///
/// Contrast on [white] and [ice] respectively: [ink] 19.1:1 and 16.4:1,
/// [volt] 7.7:1 and 6.6:1, [soft] 7.4:1 and 6.3:1, [hint] 5.4:1 and 4.6:1.
/// [onVolt] is 5.2:1 on [volt].
abstract final class AuraColors {
  /// Every screen's background.
  static const white = Color(0xFFFFFFFF);

  /// Buttons, anything picked, page titles and key numbers.
  static const volt = Color(0xFF0628FD);

  /// Progress tracks on a [volt] card.
  static const deep = Color(0xFF0419C4);

  /// Cards, fields, chips and speech bubbles.
  static const ice = Color(0xFFE8EDFE);

  /// Progress tracks, fine lines and buttons that are off.
  static const mist = Color(0xFFD3DCFD);

  /// Text.
  static const ink = Color(0xFF060A33);

  /// Quieter text.
  static const soft = Color(0xFF4A5285);

  /// Placeholders, and days that haven't come yet.
  static const hint = Color(0xFF5E6798);

  /// Off switch track. At least 3:1 against both the knob and the card.
  static const switchOff = Color(0xFF7C85B3);

  /// Quieter text on [volt].
  static const onVolt = Color(0xFFC9D3FF);

  /// The one button on an [ink] bar: Undo.
  static const onInk = Color(0xFFAEBBFF);

  /// What a field needs fixed: a calm amber brown, never red. 6:1 on
  /// [white].
  static const amber = Color(0xFF9C4A00);

  /// The white veil over a screen that's behind a sheet or a dialog.
  static const veil = Color(0xDBFFFFFF);
}

/// The soft blue light under things that float over the page.
abstract final class AuraShadows {
  static const lift = [
    BoxShadow(color: Color(0x290628FD), offset: Offset(0, 10), blurRadius: 28),
  ];

  static const bar = [
    BoxShadow(color: Color(0x3D0628FD), offset: Offset(0, 18), blurRadius: 44),
  ];

  /// Above a sheet's top edge.
  static const sheet = [
    BoxShadow(color: Color(0x240628FD), offset: Offset(0, -8), blurRadius: 36),
  ];
}
