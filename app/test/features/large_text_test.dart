import 'dart:math' as math;

import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/accessibility.dart';

void _checkWords(WidgetTester tester) {
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    if (paragraph.hasSize && paragraph.maxLines != null) {
      expect(
        paragraph.didExceedMaxLines,
        isFalse,
        reason: paragraph.text.toPlainText(),
      );
    }
  }
}

/// Check the whole page, including the parts a ListView builds on demand.
Future<void> _readPage(WidgetTester tester) async {
  final vertical = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  final position = tester.state<ScrollableState>(vertical.first).position;
  position.jumpTo(0);
  await tester.pumpAndSettle();
  for (var i = 0; i < 30; i++) {
    _checkWords(tester);
    if (position.extentAfter <= 0.01) break;
    final step = math.min(
      position.extentAfter,
      position.viewportDimension * 0.7,
    );
    position.jumpTo(position.pixels + step);
    await tester.pumpAndSettle();
  }
  expect(position.extentAfter, closeTo(0, 0.01));
  position.jumpTo(0);
  await tester.pumpAndSettle();
}

Future<void> _tabs(WidgetTester tester, double scale) async {
  final bar = find.byType(AuraTabBar);
  final labels = <double>{};
  for (final tab in AppTab.values) {
    final label = tabLabel(tab);
    final paragraph = tester.renderObject<RenderParagraph>(label);
    labels.add(paragraph.textScaler.scale(paragraph.text.style!.fontSize!));
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(
      paragraph.size.width,
      lessThanOrEqualTo((tester.getSize(bar).width - 40) / 4),
    );
  }
  expect(labels, hasLength(1));
  if (scale > 1) {
    expect(labels.single, greaterThan(12.5));
    if (tester.getSize(bar).width >= 360) {
      expect(labels.single, greaterThan(12.5 * 1.3));
    }
    expect(tester.getSize(bar).height, greaterThan(98));
  }
  for (final tab in AppTab.values) {
    await tester.tap(tabLabel(tab));
    await tester.pumpAndSettle();
    expect(tester.widget<AuraTabBar>(bar).current, tab);
    final list = tester.widget<ListView>(find.byType(ListView).first);
    final padding = list.padding!.resolve(TextDirection.ltr);
    expect(padding.bottom, greaterThanOrEqualTo(tester.getSize(bar).height));
    await _readPage(tester);
    expect(find.text(tab.label.toUpperCase()), findsOneWidget);
  }
}

void main() {
  for (final size in const [Size(320, 640), Size(360, 740), Size(412, 914)]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      for (final jeet in [false, true]) {
        final name = jeet ? 'Jeet' : 'Josh';
        testWidgets('$name at $size and $scale text', (tester) async {
          await withClock(Clock.fixed(workoutDay), () async {
            await openScreen(
              tester,
              Routes.today,
              size,
              scale: scale,
              jeet: jeet,
              still: jeet,
            );
            final day = find.byType(DaySwitch);
            expect(
              Titles.of(tester.element(day)),
              jeet ? Who.jeet : Who.josh,
            );
            final targets = find.text('Targets');
            final key = targets.evaluate().isEmpty
                ? find.byTooltip('Targets')
                : targets;
            if (scale > 1) expect(targets, findsOneWidget);
            if (scale == 2) {
              expect(
                tester.getTopLeft(key).dy,
                greaterThan(tester.getBottomLeft(day).dy),
              );
            }
            final before = (tester.getRect(day), tester.getRect(key));
            await tester.tap(find.text('Yesterday'));
            await tester.pumpAndSettle();
            expect(tester.widget<DaySwitch>(day).isToday, isFalse);
            expect((tester.getRect(day), tester.getRect(key)), before);
            await tester.tap(key);
            await tester.pumpAndSettle();
            expect(find.text('YOUR PLAN'), findsOneWidget);
            await _readPage(tester);
            await tester.tap(find.byTooltip('Back').last);
            await tester.pumpAndSettle();
            await tester.tap(
              find.descendant(of: day, matching: find.text('Today')),
            );
            await tester.pumpAndSettle();
            await tapVisible(tester, find.text('Log food'));
            expect(find.text('Search'), findsOneWidget);
            await _readPage(tester);
            for (final mode in ['Saved', 'Quick add', 'AI']) {
              await tester.tap(find.text(mode).first);
              await tester.pumpAndSettle();
              await _readPage(tester);
            }
            await tester.pageBack();
            await tester.pumpAndSettle();
            await _tabs(tester, scale);
          });
        });
      }

      testWidgets('account dialogs at $size and $scale text', (tester) async {
        await withClock(Clock.fixed(workoutDay), () async {
          await openScreen(
            tester,
            Routes.today,
            size,
            scale: scale,
            signedIn: true,
            still: true,
          );
          await tester.tap(find.byTooltip(RegExp('^Account')).first);
          await tester.pumpAndSettle();
          _checkWords(tester);
          for (final action in [
            'Restore from a backup',
            'Sign out',
            'Delete account',
          ]) {
            await tapVisible(tester, find.text(action));
            final dialog = find.byType(AlertDialog);
            expect(tester.widget<AlertDialog>(dialog).scrollable, isTrue);
            _checkWords(tester);
            final cancel = find.descendant(
              of: dialog,
              matching: find.byType(TextButton),
            ).first;
            await tester.tap(cancel);
            await tester.pumpAndSettle();
            expect(dialog, findsNothing);
          }
        });
      });

      testWidgets('sign-in at $size and $scale text', (tester) async {
        await withClock(Clock.fixed(workoutDay), () async {
          await openScreen(tester, Routes.signIn, size, scale: scale);
          expect(find.text(consentText), findsOneWidget);
          await _readPage(tester);
          await tapVisible(tester, find.byType(Checkbox));
          await tester.ensureVisible(find.text('Create account'));
          await tester.pumpAndSettle();
          expect(find.text('Create account').hitTestable(), findsOneWidget);
        });
      });
    }
  }
}
