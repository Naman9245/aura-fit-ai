import 'dart:math' as math;

import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/says.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/accessibility.dart';

void _checkWords(WidgetTester tester) {
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    if (!paragraph.hasSize) continue;
    final words = paragraph.text.toPlainText();
    for (final match in RegExp(r'[A-Za-z’]{2,}').allMatches(words)) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: match.start, extentOffset: match.end),
      );
      if (boxes.map((b) => b.top.round()).toSet().length > 1 &&
          boxes.last.top - boxes.first.top > 5) {
        fail('Split "${match[0]}" in "$words"');
      }
    }
    if (paragraph.maxLines != null) {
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

void _checkLabels(WidgetTester tester, Iterable<Finder> labels) {
  final sizes = <double>{};
  for (final label in labels) {
    final paragraph = tester.renderObject<RenderParagraph>(label);
    sizes.add(paragraph.textScaler.scale(paragraph.text.style!.fontSize!));
    expect(paragraph.didExceedMaxLines, isFalse);
  }
  expect(sizes, hasLength(1));
  expect(sizes.single, greaterThanOrEqualTo(14.5));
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
    final pill = find.descendant(of: bar, matching: find.byType(AnimatedScale));
    final bounds = tester.getRect(pill);
    final label = tester.getRect(tabLabel(tab));
    final child = tester.widget<AnimatedScale>(pill).child! as DecoratedBox;
    final shape = (child.decoration as ShapeDecoration).shape.getOuterPath(
      bounds,
    );
    expect(label.left, greaterThanOrEqualTo(bounds.left + 8));
    expect(label.right, lessThanOrEqualTo(bounds.right - 8));
    for (final corner in [
      label.topLeft,
      label.topRight,
      label.bottomLeft,
      label.bottomRight,
    ]) {
      expect(shape.contains(corner), isTrue, reason: '${tab.label} at $corner');
    }
    final list = tester.widget<ListView>(find.byType(ListView).first);
    final padding = list.padding!.resolve(TextDirection.ltr);
    expect(padding.bottom, greaterThanOrEqualTo(tester.getSize(bar).height));
    await _readPage(tester);
    expect(find.text(tab.label.toUpperCase()), findsOneWidget);
  }
}

void main() {
  for (final jeet in [false, true]) {
    for (final route in [Routes.food, Routes.today]) {
      testWidgets('$route speech clears the controls at 200% (Jeet $jeet)', (
        tester,
      ) async {
        await withClock(Clock.fixed(workoutDay), () async {
          const size = Size(320, 640);
          await openScreen(
            tester,
            route,
            size,
            scale: 2,
            jeet: jeet,
            still: true,
            halfEaten: route == Routes.today,
          );
          final bubble = find.byType(SaysBubble);
          expect(bubble, findsOneWidget);
          final rect = tester.getRect(bubble);
          expect(rect.intersect(Offset.zero & size), rect);
          final taps = find.byWidgetPredicate(
            (w) =>
                w is GestureDetector && w.onTap != null ||
                w is InkResponse && w.onTap != null ||
                w is ButtonStyleButton && w.enabled,
          );
          for (final target in tester.renderObjectList<RenderBox>(taps)) {
            if (!target.hasSize) continue;
            final area = MatrixUtils.transformRect(
              target.getTransformTo(null),
              Offset.zero & target.size,
            );
            expect(
              rect.deflate(0.01).overlaps(area),
              isFalse,
              reason: '$rect over $area',
            );
          }
          _checkWords(tester);
        });
      });
    }
  }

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
            _checkLabels(tester, [
              for (final label in ['Yesterday', 'Today'])
                find.descendant(of: day, matching: find.text(label)),
            ]);
            expect(Titles.of(tester.element(day)), jeet ? Who.jeet : Who.josh);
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
            _checkLabels(tester, [
              for (final label in ['Search', 'AI', 'Saved', 'Quick add'])
                find.text(label).first,
            ]);
            await _readPage(tester);
            for (final mode in ['Saved', 'Quick add', 'AI']) {
              await tester.ensureVisible(find.text(mode).first);
              await tester.pumpAndSettle();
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
            final cancel = find
                .descendant(of: dialog, matching: find.byType(TextButton))
                .first;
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
