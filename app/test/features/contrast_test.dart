import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/accessibility.dart';

double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

// Flutter's textContrastGuideline samples one pixel per point. Thin strokes
// blend into the background there, even after the tab animation settles.
// Sample at four pixels per point and compare the two most common colours.
// Either one can be the letters, especially for very heavy type.
Future<void> _checkPaint(WidgetTester tester) async {
  final view = tester.binding.renderViews.first;
  final dpr = view.flutterView.devicePixelRatio;
  const sharp = 4.0;
  final image = (await tester.runAsync(
    () => (view.debugLayer! as OffsetLayer).toImage(
      Offset.zero & (view.size * dpr),
      pixelRatio: sharp / dpr,
    ),
  ))!;
  try {
    final bytes = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    var checked = 0;
    for (final element in find.byType(RichText).hitTestable().evaluate()) {
      // Disabled actions such as Continue with Google before consent
      // are exempt. Check them if they become enabled.
      if (element.findAncestorWidgetOfExactType<FilledButton>()?.enabled ==
              false ||
          element.findAncestorWidgetOfExactType<TextButton>()?.enabled ==
              false) {
        continue;
      }
      final box = element.renderObject! as RenderParagraph;
      final style = box.text.style;
      if (style?.color == null || box.text.toPlainText().trim().isEmpty) {
        continue;
      }
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      final counts = <int, int>{};
      for (var y = (rect.top * sharp).floor(); y < rect.bottom * sharp; y++) {
        for (var x = (rect.left * sharp).floor(); x < rect.right * sharp; x++) {
          if (x < 0 || y < 0 || x >= image.width || y >= image.height) continue;
          final pixel = bytes.getUint32((y * image.width + x) * 4);
          counts[pixel] = (counts[pixel] ?? 0) + 1;
        }
      }
      final common = counts.entries.toList()..sort((a, b) => b.value - a.value);
      final words = box.text.toPlainText();
      expect(common.length, greaterThan(1), reason: words);
      Color rgba(int value) => Color((value >> 8) | ((value & 255) << 24));
      final first = rgba(common.first.key);
      final second = rgba(common[1].key);
      final size = style?.fontSize ?? 0;
      final bold = (style?.fontWeight?.value ?? 400) >= 700;
      final large = size >= 24 || (bold && size >= 18.66);
      expect(
        _contrast(first, second),
        greaterThanOrEqualTo(large ? 3.0 : 4.5),
        reason: '$words ($first and $second)',
      );
      checked++;
    }
    expect(checked, greaterThan(0));
  } finally {
    image.dispose();
  }
}

void main() {
  test('text and icon colours have enough contrast on their surfaces', () {
    for (final (background, foregrounds) in [
      for (final surface in [AuraColors.white, AuraColors.ice])
        (
          surface,
          [
            AuraColors.ink,
            AuraColors.soft,
            AuraColors.volt,
            AuraColors.hint,
            AuraColors.amber,
          ],
        ),
      (AuraColors.volt, [AuraColors.white, AuraColors.onVolt]),
      (AuraColors.ink, [AuraColors.white, AuraColors.onInk]),
      (AuraColors.mist, [AuraColors.ink, AuraColors.soft, AuraColors.volt]),
    ]) {
      for (final foreground in foregrounds) {
        expect(
          _contrast(foreground, background),
          greaterThanOrEqualTo(4.5),
          reason: '$foreground on $background',
        );
      }
    }
    // Icons on a pale track can use the lower limit for graphics.
    expect(
      _contrast(AuraColors.hint, AuraColors.mist),
      greaterThanOrEqualTo(3),
    );
    for (final surface in [AuraColors.white, AuraColors.ice]) {
      expect(_contrast(AuraColors.switchOff, surface), greaterThanOrEqualTo(3));
    }
  });

  for (final route in [...tabs, Routes.signIn]) {
    testWidgets('settled text contrast on $route', (tester) async {
      await withClock(Clock.fixed(workoutDay), () async {
        await openScreen(tester, route, const Size(360, 740));
        // Wait for the sliding pill and the label colour to finish together.
        if (route == Routes.signIn) {
          await tester.ensureVisible(find.text(consentText));
        }
        await tester.pumpAndSettle();
        if (route == Routes.signIn) {
          final consent = tester.widget<Text>(find.text(consentText));
          expect(consent.style!.color, AuraColors.ink);
        } else {
          final other = route == Routes.today ? AppTab.food : AppTab.today;
          final label = tester.widget<Text>(tabLabel(other));
          expect(label.style!.color, AuraColors.soft);
        }
        await _checkPaint(tester);
      });
    });
  }
}
