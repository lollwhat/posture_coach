/// The fonts are bundled assets, never fetched (visual design spec section
/// 3, NF-4), and the theme uses them.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/theme/tokens.dart';

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();

  test('Inter 400/500/600 and Space Grotesk 400 are registered', () {
    expect(pubspec, contains('- family: Inter'));
    expect(pubspec, contains('- family: Space Grotesk'));
    for (final (asset, weight) in [
      ('assets/fonts/Inter-Regular.ttf', null),
      ('assets/fonts/Inter-Medium.ttf', 500),
      ('assets/fonts/Inter-SemiBold.ttf', 600),
      ('assets/fonts/SpaceGrotesk-Regular.ttf', null),
    ]) {
      expect(pubspec, contains('- asset: $asset'));
      if (weight != null) {
        expect(pubspec, contains('- asset: $asset\n          weight: $weight'));
      }
      expect(File(asset).lengthSync(), greaterThan(50000), reason: asset);
    }
  });

  test('each font ships with its SIL Open Font License text', () {
    for (final licence in [
      'assets/fonts/Inter-OFL.txt',
      'assets/fonts/SpaceGrotesk-OFL.txt',
    ]) {
      expect(
        File(licence).readAsStringSync(),
        contains('SIL Open Font License, Version 1.1'),
        reason: licence,
      );
    }
  });

  test('no runtime font loader', () {
    expect(pubspec, isNot(contains('google_fonts')));
  });

  test('the theme sets Inter for text and Space Grotesk for big numbers', () {
    final text = buildAppTheme().textTheme;
    for (final style in [
      text.headlineLarge,
      text.titleMedium,
      text.bodyLarge,
      text.bodyMedium,
      text.labelSmall,
    ]) {
      expect(style?.fontFamily, Fonts.inter);
    }
    expect(text.displayLarge?.fontFamily, Fonts.spaceGrotesk);
  });
}
