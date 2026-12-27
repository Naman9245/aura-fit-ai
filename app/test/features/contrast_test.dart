import 'dart:math' as math;

import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/accessibility.dart';

double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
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
    expect(_contrast(AuraColors.hint, AuraColors.mist), greaterThanOrEqualTo(3));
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
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      });
    });
  }
}
