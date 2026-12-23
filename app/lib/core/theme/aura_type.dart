import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// The letters. Josh's are wide and Jeet's are tall, both cut from Anybody;
/// reading text is Anek Latin. Sizes follow the phone's font size setting.
abstract final class AuraType {
  static const wideFamily = 'AnybodyWide';
  static const tallFamily = 'AnybodyTall';
  static const smallFamily = 'AnybodySmall';
  static const blackFamily = 'AnybodyBlack';
  static const bodyFamily = 'AnekLatin';

  static const _even = TextLeadingDistribution.even;
  static const _tabular = [FontFeature.tabularFigures()];

  /// Josh's wide letters: page titles, headings and what he says.
  static TextStyle wide(double size, {Color? color, double height = 1.18}) =>
      TextStyle(
        fontFamily: wideFamily,
        fontWeight: FontWeight.w800,
        fontSize: size,
        height: height,
        letterSpacing: -0.005 * size,
        leadingDistribution: _even,
        fontFeatures: _tabular,
        color: color,
      );

  /// Tall letters: every number, and the titles once Jeet takes over. Small
  /// ones are a lighter cut of the same width, so a 0 doesn't fill in.
  static TextStyle tall(double size, {Color? color, double height = 0.86}) =>
      TextStyle(
        fontFamily: size < 36 ? smallFamily : tallFamily,
        fontWeight: size < 36 ? FontWeight.w800 : FontWeight.w900,
        fontSize: size,
        height: height,
        letterSpacing: -0.01 * size,
        leadingDistribution: _even,
        fontFeatures: _tabular,
        color: color,
      );

  /// Tall letters as big as a screen: with a little air, or seams show
  /// where they touch.
  static TextStyle tallBig(double size, {Color? color}) =>
      tall(size, color: color).copyWith(letterSpacing: 0.014 * size);

  /// The heavy middle width, for the words stacked in the push.
  static TextStyle black(double size, {Color? color, double height = 0.98}) =>
      TextStyle(
        fontFamily: blackFamily,
        fontWeight: FontWeight.w900,
        fontSize: size,
        height: height,
        letterSpacing: -0.01 * size,
        leadingDistribution: _even,
        color: color,
      );

  /// Reading text.
  static TextStyle body(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double height = 1.42,
  }) => TextStyle(
    fontFamily: bodyFamily,
    fontWeight: weight,
    fontSize: size,
    height: height,
    letterSpacing: 0,
    leadingDistribution: _even,
    fontFeatures: _tabular,
    color: color,
  );

  /// The size that makes [text] exactly [width] wide in [style]'s letters,
  /// and no bigger than [max].
  static double fit(
    String text,
    TextStyle Function(double size) style, {
    required double width,
    required double max,
  }) {
    double at(double size) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style(size)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final at100 = at(100);
    if (at100 <= 0) return max;
    var size = math.min(100 * width / at100, max);
    // Small letters can be another cut, a touch wider or narrower.
    final now = at(size);
    if (now > width) size *= width / now;
    return size;
  }
}
