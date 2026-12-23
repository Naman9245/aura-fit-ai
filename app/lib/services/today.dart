import 'dart:async';

import 'package:aurafit/data/log_repository.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Today's diary day. It moves on at midnight, whether the app is open then
/// or comes back later, so what's logged always goes on the day it's for,
/// and the streak knows when a day is over.
final todayProvider = NotifierProvider<Today, DateTime>(Today.new);

class Today extends Notifier<DateTime> {
  Timer? _midnight;

  @override
  DateTime build() {
    final listener = AppLifecycleListener(onResume: _look);
    ref.onDispose(() {
      listener.dispose();
      _midnight?.cancel();
    });
    return _wait();
  }

  void _look() {
    final day = _wait();
    if (day != state) state = day;
  }

  /// The day it is, with a look again once it's over.
  DateTime _wait() {
    final now = clock.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight?.cancel();
    // A second late rather than a moment early.
    _midnight = Timer(next.difference(now) + const Duration(seconds: 1), _look);
    return diaryDay(now);
  }
}
