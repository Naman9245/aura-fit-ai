import 'dart:async';
import 'dart:io';

import 'package:aurafit/buddies/art.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs before every test file here.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The binding turns every request away; the sync tests talk to a server of
  // their own on this computer.
  HttpOverrides.global = null;
  // The app's own letters, so words take the room they take on a phone and
  // anything that doesn't fit shows up as an overflow.
  await loadAuraFonts();
  // Josh and Jeet aren't drawn: they never stand still, so a screen with one
  // of them would never settle. Tests about them bring them back.
  BuddyArt.unavailable = true;
  await testMain();
}

/// Tests write in a font of plain boxes unless they're given a real one.
Future<void> loadAuraFonts() async {
  const files = {
    'AnybodyWide': ['AnybodyWide'],
    'AnybodyTall': ['AnybodyTall'],
    'AnybodySmall': ['AnybodySmall'],
    'AnybodyBlack': ['AnybodyBlack'],
    'AnekLatin': [
      'AnekLatin-Regular',
      'AnekLatin-Medium',
      'AnekLatin-SemiBold',
      'AnekLatin-Bold',
    ],
  };
  for (final MapEntry(key: family, value: names) in files.entries) {
    final loader = FontLoader(family);
    for (final name in names) {
      loader.addFont(rootBundle.load('assets/fonts/$name.ttf'));
    }
    await loader.load();
  }
}
