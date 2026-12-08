/// The font is a bundled asset, never fetched (visual design spec section
/// 8, D54, NF-4): one font, Manrope, for all text since D56.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show FontFeature, FontVariation;

import 'package:flutter/painting.dart' show FontWeight;

import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/theme/tokens.dart';

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();

  test('Manrope is registered and bundled (D56)', () {
    expect(pubspec, contains('- family: Manrope'));
    const asset = 'assets/fonts/Manrope-Variable.ttf';
    expect(pubspec, contains('- asset: $asset'));
    expect(File(asset).lengthSync(), greaterThan(50000), reason: asset);
  });

  test('Manrope ships with its SIL Open Font License text', () {
    expect(
      File('assets/fonts/Manrope-OFL.txt').readAsStringSync(),
      contains('SIL Open Font License, Version 1.1'),
    );
  });

  test('Manrope has tabular figures (the tnum feature) for the rep count '
      'and countdowns (D56)', () {
    expect(
      _hasFeature(File('assets/fonts/Manrope-Variable.ttf'), 'tnum'),
      isTrue,
    );
  });

  test('no runtime font loader', () {
    expect(pubspec, isNot(contains('google_fonts')));
  });

  test('Space Grotesk (D54), Inter and Newsreader (D56) are gone', () {
    for (final family in ['Space Grotesk', 'Inter', 'Newsreader']) {
      expect(pubspec, isNot(contains('family: $family')), reason: family);
    }
    for (final file in [
      'SpaceGrotesk-Regular.ttf',
      'SpaceGrotesk-OFL.txt',
      'Inter-Regular.ttf',
      'Inter-Medium.ttf',
      'Inter-SemiBold.ttf',
      'Inter-OFL.txt',
      'Newsreader-Variable.ttf',
      'Newsreader-OFL.txt',
    ]) {
      expect(File('assets/fonts/$file').existsSync(), isFalse, reason: file);
    }
  });

  test('every style uses tabular figures', () {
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

  test('names and notes use Manrope: names 600 with tight spacing, the '
      'note 400 (D56)', () {
    final serif = buildAppTheme().extension<SerifText>()!;
    for (final style in [
      serif.nameDisplay,
      serif.nameLarge,
      serif.nameMedium,
      serif.nameSmall,
      serif.item,
      serif.itemSmall,
    ]) {
      expect(style.fontFamily, Fonts.manrope);
      expect(style.fontWeight, FontWeight.w600);
      expect(style.fontVariations, contains(const FontVariation.weight(600)));
      expect(style.letterSpacing, lessThan(0));
      expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
    }
    expect(serif.note.fontFamily, Fonts.manrope);
    expect(serif.note.fontWeight, FontWeight.w400);
    expect(
      serif.note.fontVariations,
      contains(const FontVariation.weight(400)),
    );
  });

  test('the theme sets Manrope for text and big numbers, its weight on the '
      'weight axis', () {
    final theme = buildAppTheme();
    final text = theme.textTheme;
    for (final style in [
      text.displayLarge,
      text.headlineLarge,
      text.headlineMedium,
      text.titleMedium,
      text.bodyLarge,
      text.bodyMedium,
      text.labelSmall,
    ]) {
      expect(style?.fontFamily, Fonts.manrope);
      expect(
        style?.fontVariations,
        contains(FontVariation.weight(style!.fontWeight!.value.toDouble())),
      );
    }
  });
}

/// Whether the OpenType font in [file] lists [tag] in its GSUB feature
/// list.
bool _hasFeature(File file, String tag) {
  final b = ByteData.sublistView(file.readAsBytesSync());
  final tables = b.getUint16(4);
  for (var i = 0; i < tables; i++) {
    final rec = 12 + 16 * i;
    final name = String.fromCharCodes(Uint8List.sublistView(b, rec, rec + 4));
    if (name != 'GSUB') continue;
    final gsub = b.getUint32(rec + 8);
    final featureList = gsub + b.getUint16(gsub + 6);
    final count = b.getUint16(featureList);
    for (var f = 0; f < count; f++) {
      final at = featureList + 2 + 6 * f;
      final featureTag = String.fromCharCodes(
        Uint8List.sublistView(b, at, at + 4),
      );
      if (featureTag == tag) return true;
    }
  }
  return false;
}
