import 'package:aurafit/core/theme/aura_theme.dart';
import 'package:aurafit/features/progress/calendar.dart';
import 'package:aurafit/services/streak.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 12, 23);
final _all = StreakNeed.values.toSet();

DateTime _dec(int day) => DateTime(2026, 12, day);

StreakDiary _diary(Iterable<DateTime> days) =>
    StreakDiary([for (final day in days) (day: day, has: _all, byHand: true)]);

Future<void> _show(
  WidgetTester tester,
  StreakDiary diary, {
  DateTime? month,
  bool still = false,
  bool settle = true,
  ValueChanged<DateTime>? onPick,
}) async {
  tester.view
    ..physicalSize = const Size(411, 700)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAuraTheme(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Scaffold(
          body: MonthCalendar(
            month: month ?? DateTime(2026, 12),
            today: _today,
            start: DateTime(2026, 11, 20),
            diary: diary,
            logged: const {},
            onPick: onPick ?? (_) {},
            onPrevious: null,
            onNext: null,
          ),
        ),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

final _painted = find.byWidgetPredicate(
  (w) => w is CustomPaint && '${w.painter.runtimeType}'.contains('BarsPainter'),
);

/// The bars that join days in a row, as they're drawn.
List<RRect> _bars(WidgetTester tester) {
  final canvas = TestRecordingCanvas();
  tester
      .widget<CustomPaint>(_painted)
      .painter!
      .paint(canvas, tester.getSize(_painted));
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawRRect)
        call.invocation.positionalArguments.first as RRect,
  ];
}

/// How many days wide [bar] is.
int _days(WidgetTester tester, RRect bar) =>
    (bar.width / (tester.getSize(_painted).width / 7)).round();

void main() {
  testWidgets('days here and there are dots, and days in a row are one bar', (
    tester,
  ) async {
    // Days like these once added up to a streak of four.
    await _show(tester, _diary([_dec(1), _dec(8), _dec(10), _dec(15)]));
    expect(_bars(tester), isEmpty);
    for (final day in [1, 8, 10, 15]) {
      expect(
        find.bySemanticsLabel('$day December: counts for your streak'),
        findsOneWidget,
      );
    }
    expect(find.bySemanticsLabel('9 December: no log'), findsOneWidget);

    await _show(tester, _diary([_dec(1), _dec(2), _dec(3), _dec(10)]));
    final bar = _bars(tester).single;
    expect(_days(tester, bar), 3);
    // Round at both ends: it starts and stops there.
    expect(bar.blRadiusX, bar.height / 2);
    expect(bar.trRadiusX, bar.height / 2);
  });

  testWidgets('a streak runs on over weeks and months', (tester) async {
    // From 28 November to 9 December: a Saturday to a Wednesday.
    final diary = _diary([
      for (var i = 0; i < 12; i++) DateTime(2026, 11, 28 + i),
    ]);
    await _show(tester, diary);
    final december = _bars(tester);
    // Tuesday the 1st to Sunday the 6th, and Monday to Wednesday.
    expect([for (final bar in december) _days(tester, bar)], [6, 3]);
    final [first, second] = december;
    for (final (radius, open) in [
      (first.tlRadiusX, true),
      (first.trRadiusX, true),
      (second.tlRadiusX, true),
      (second.trRadiusX, false),
    ]) {
      expect(radius, open ? 6 : first.height / 2);
    }
    // They run on to the edge of the week.
    expect(second.left, 0);

    await _show(tester, diary, month: DateTime(2026, 11));
    final november = _bars(tester);
    expect([for (final bar in november) _days(tester, bar)], [2, 1]);
    expect(november.last.trRadiusX, 6);
  });

  testWidgets('today joins the bar once it counts', (tester) async {
    final yesterday = [_dec(20), _dec(21), _dec(22)];
    await _show(tester, _diary(yesterday));
    // The 20th is a Sunday, on its own in its row but part of a streak.
    expect([for (final bar in _bars(tester)) _days(tester, bar)], [1, 2]);
    expect(
      find.bySemanticsLabel(
        '23 December, today: water, steps and weight still to log',
      ),
      findsOneWidget,
    );

    await _show(tester, _diary([...yesterday, _today]), settle: false);
    final before = _bars(tester).last.width;
    await tester.pump(const Duration(milliseconds: 60));
    final growing = _bars(tester).last.width;
    expect(growing, greaterThan(before));
    await tester.pumpAndSettle();
    expect(_bars(tester).last.width, greaterThan(growing));
    expect(_days(tester, _bars(tester).last), 3);
    expect(
      find.bySemanticsLabel('23 December, today: counts for your streak'),
      findsOneWidget,
    );
  });

  testWidgets('with less motion it’s all there at once', (tester) async {
    await _show(
      tester,
      _diary([_dec(21), _dec(22), _today]),
      still: true,
      settle: false,
    );
    expect(_days(tester, _bars(tester).single), 3);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a day that has been opens, and one to come doesn’t', (
    tester,
  ) async {
    final picked = <DateTime>[];
    await _show(tester, _diary([_dec(1)]), onPick: picked.add);
    for (final day in ['1', '9', '23', '24']) {
      await tester.tap(find.text(day));
    }
    await tester.pumpAndSettle();
    expect(picked, [_dec(1), _dec(9), _today]);
  });
}
