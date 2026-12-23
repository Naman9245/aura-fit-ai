import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers "Not now" on the sign-in page. An account is optional, so a
/// plan kept only on this phone doesn't stop every start of the app: it asks
/// again after [quiet], and the dot on the account button is there meanwhile.
abstract final class NotNow {
  static const _key = 'sign_in.not_now';
  static const quiet = Duration(days: 7);

  static Future<void> remember() async {
    try {
      final settings = await SharedPreferences.getInstance();
      await settings.setInt(_key, clock.now().millisecondsSinceEpoch);
    } on Object catch (error) {
      debugPrint('AURA: "Not now" wasn\'t kept (${error.runtimeType})');
    }
  }

  /// Whether it was said lately. Never holds the app up: if the phone's
  /// settings can't be read quickly, it asks.
  static Future<bool> saidLately() async {
    try {
      final settings = await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 400),
      );
      final said = settings.getInt(_key);
      if (said == null) return false;
      final since = clock.now().difference(
        DateTime.fromMillisecondsSinceEpoch(said),
      );
      return !since.isNegative && since < quiet;
    } on Object {
      return false;
    }
  }
}
