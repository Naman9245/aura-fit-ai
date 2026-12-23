import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers that Josh has said hello on this phone. Someone whose plan is
/// older than Josh and Jeet meets them once, the first time they open the app
/// after the update.
abstract final class StorySeen {
  static const _key = 'story.seen';

  static Future<void> remember() async {
    try {
      final settings = await SharedPreferences.getInstance();
      await settings.setBool(_key, true);
    } on Object catch (error) {
      debugPrint('AURA: the story will play again (${error.runtimeType})');
    }
  }

  /// Never holds the app up: if the phone's settings can't be read quickly,
  /// the app just opens.
  static Future<bool> already() async {
    try {
      final settings = await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 400),
      );
      return settings.getBool(_key) ?? false;
    } on Object {
      return true;
    }
  }
}

/// The screen the story opens at its end, with its arguments.
@immutable
class StoryThen {
  const StoryThen(this.location, [this.extra]);

  final String location;
  final Object? extra;
}
