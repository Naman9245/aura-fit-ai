import 'dart:async';

import 'package:aurafit/app.dart';
import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/account/not_now.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/features/opening/opening.dart';
import 'package:aurafit/features/startup/start_up.dart';
import 'package:aurafit/features/story/story_seen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installErrorHooks();
  LicenseRegistry.addLicense(_fontLicences);
  await startCrashReports();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Dark status-bar icons on the white background.
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);

  final opening = openingForToday();
  // Whoever's in the app gets ready while the rest does. If a phone can't
  // draw them, the app opens without them.
  unawaited(opening.then((o) => BuddyArt.load(first: o.who)));
  await startUp(() => openDiary(opening));
}

/// The app at its first screen, with the diary open. When the diary won't
/// open, everything's let go again, so the next try starts afresh.
Future<Widget> openDiary(
  Future<Opening> opening, {
  ProviderContainer Function() newContainer = ProviderContainer.new,
}) async {
  final container = newContainer();
  try {
    final (location, extra) = await startingPoint(container);
    return UncontrolledProviderScope(
      container: container,
      child: AuraApp(
        startAt: location,
        startExtra: extra,
        // Someone new gets the whole story instead.
        opening: location == Routes.intro || location == Routes.onboarding
            ? null
            : await opening,
      ),
    );
  } on Object {
    // One that never opened may not close either, and can't be waited for.
    await container
        .read(appDatabaseProvider)
        .close()
        .timeout(const Duration(seconds: 2))
        .catchError((Object _) {});
    container.dispose();
    rethrow;
  }
}

/// The first screen and its arguments, decided before the first frame from
/// the phone alone, so it never waits on the network: the opening story with
/// no plan yet, sign-in for a plan kept only here, a page that waits for a
/// plan still on its way from the account, else Today.
///
/// A plan from before Josh and Jeet gets their story once, ahead of that:
/// but not while someone else is signed in, as it shows the plan.
Future<(String, Object?)> startingPoint(ProviderContainer container) async {
  final (location, extra) = await _firstScreen(container);
  final planless =
      location == Routes.intro ||
      location == Routes.onboarding ||
      location == Routes.yourPlan;
  final locked =
      extra is SignInArgs && extra.reason == SignInReason.otherAccount;
  if (planless || locked || await StorySeen.already()) return (location, extra);
  return (Routes.intro, StoryThen(location, extra));
}

Future<(String, Object?)> _firstScreen(ProviderContainer container) async {
  final hasProfile = await container
      .read(profileRepositoryProvider)
      .hasProfile();
  final account = await _savedSignIn(container);
  final owner = await container.read(accountDataProvider).owner();
  if (account != null && owner != null) {
    // The app can close between signing in and clearing the last person's
    // plan off the phone. Until that's settled, none of it opens.
    if (owner.accountId != account.id) {
      return (
        Routes.signIn,
        const SignInArgs(reason: SignInReason.otherAccount),
      );
    }
    final plan = await container.read(accountDataProvider).plan();
    return (Routes.forPlan(plan), null);
  }
  if (account != null) {
    // It closed before they agreed to keep anything in the account, so they
    // aren't signed in yet. The phone forgets it at once; only telling the
    // server takes a network, and nothing here waits for that.
    unawaited(container.read(accountServiceProvider).signOut());
  }
  // Someone new meets Josh first; his story asks the questions.
  if (!hasProfile) return (Routes.intro, null);
  if (!container.read(accountServiceProvider).canSignIn) {
    return (Routes.today, null);
  }
  if (owner == null && await NotNow.saidLately()) return (Routes.today, null);
  return (
    Routes.signIn,
    SignInArgs(
      reason: owner == null
          ? SignInReason.savePlan
          : await container.read(accountDataProvider).deletionAsked()
          ? SignInReason.deleting
          : SignInReason.expired,
      email: owner?.email,
    ),
  );
}

/// The sign-in kept on the phone, if any. Reading it needs no network; if
/// it can't be read at all, the app starts signed out rather than not at
/// all.
Future<Account?> _savedSignIn(ProviderContainer container) async {
  try {
    return await container
        .read(accountServiceProvider)
        .watch()
        .first
        .timeout(const Duration(seconds: 3));
  } on Object catch (error) {
    debugPrint(
      'AURA: the saved sign-in couldn\'t be read (${error.runtimeType})',
    );
    return null;
  }
}

/// The bundled fonts' licences, for the app's licence page.
Stream<LicenseEntry> _fontLicences() async* {
  for (final (family, file) in [
    ('Anybody', 'OFL-Anybody.txt'),
    ('Anek Latin', 'OFL-AnekLatin.txt'),
  ]) {
    yield LicenseEntryWithLineBreaks([
      family,
    ], await rootBundle.loadString('assets/fonts/$file'));
  }
}
