/// The fonts are bundled assets, never fetched (visual design spec section
/// 8, D54, NF-4), and the theme uses them.
library;

import 'dart:io';
import 'dart:ui' show FontFeature, FontVariation;

import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/theme/tokens.dart';

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();

  test('Inter 400/500/600 and Newsreader are registered', () {
    expect(pubspec, contains('- family: Inter'));
    expect(pubspec, contains('- family: Newsreader'));
    for (final (asset, weight) in [
      ('assets/fonts/Inter-Regular.ttf', null),
      ('assets/fonts/Inter-Medium.ttf', 500),
      ('assets/fonts/Inter-SemiBold.ttf', 600),
      ('assets/fonts/Newsreader-Variable.ttf', null),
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
      'assets/fonts/Newsreader-OFL.txt',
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

  test('Space Grotesk is gone (D54)', () {
    expect(pubspec, isNot(contains('Space Grotesk')));
    expect(File('assets/fonts/SpaceGrotesk-Regular.ttf').existsSync(), isFalse);
    expect(File('assets/fonts/SpaceGrotesk-OFL.txt').existsSync(), isFalse);
  });

  test('every Inter style uses tabular figures', () {
    final text = buildAppTheme().textTheme;
    for (final style in [
      text.displayLarge,
      text.headlineMedium,
      text.titleMedium,
      text.bodyMedium,
      text.labelLarge,
    ]) {
      expect(style?.fontFeatures, contains(const FontFeature.tabularFigures()));
    }
  });

  test('serif styles use Newsreader with its weight and size axes', () {
    final serif = buildAppTheme().extension<SerifText>()!;
    for (final style in [
      serif.nameDisplay,
      serif.nameLarge,
      serif.nameMedium,
      serif.nameSmall,
      serif.item,
      serif.itemSmall,
      serif.note,
    ]) {
      expect(style.fontFamily, Fonts.newsreader);
      expect(style.fontVariations, contains(const FontVariation.weight(400)));
      expect(
        style.fontVariations,
        contains(FontVariation.opticalSize(style.fontSize!)),
      );
    }
  });

  test('the theme sets Inter for text and big numbers', () {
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
    expect(text.displayLarge?.fontFamily, Fonts.inter);
  });
}
