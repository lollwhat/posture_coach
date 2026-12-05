/// Token contrast (visual design spec section 6, NF-8): every
/// text/background pair the theme uses reaches 4.5:1, and lines or shapes
/// that carry meaning reach 3:1.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/app/theme/app_theme.dart';
import 'package:posture_coach/app/theme/tokens.dart';

/// WCAG 2.x contrast ratio, written out here rather than taken from the
/// code under test.
double contrast(Color a, Color b) {
  double channel(double c) =>
      c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  double lum(Color c) =>
      0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
  final (la, lb) = (lum(a), lum(b));
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('the formula matches known WCAG ratios', () {
    expect(
      contrast(const Color(0xFF000000), const Color(0xFFFFFFFF)),
      closeTo(21, 0.01),
    );
    expect(
      contrast(const Color(0xFF777777), const Color(0xFFFFFFFF)),
      closeTo(4.48, 0.01),
    );
  });

  test('every token pair reaches its minimum contrast', () {
    for (final p in contrastPairs) {
      expect(
        contrast(p.foreground, p.background),
        greaterThanOrEqualTo(p.min),
        reason:
            '${p.name}: '
            '${contrast(p.foreground, p.background).toStringAsFixed(2)}:1, '
            'needs ${p.min}:1',
      );
    }
  });

  test('the pairs the built theme puts on screen reach 4.5:1', () {
    final theme = buildAppTheme();
    final s = theme.colorScheme;
    final c = theme.extension<CoachColors>()!;
    final text = {
      'onSurface/surface': (s.onSurface, s.surface),
      'onSurface/ground': (s.onSurface, theme.scaffoldBackgroundColor),
      'onSurfaceVariant/surface': (s.onSurfaceVariant, s.surface),
      'onSurfaceVariant/ground': (
        s.onSurfaceVariant,
        theme.scaffoldBackgroundColor,
      ),
      'onPrimary/primary': (s.onPrimary, s.primary),
      'onSecondary/secondary': (s.onSecondary, s.secondary),
      'onSecondaryContainer/secondaryContainer': (
        s.onSecondaryContainer,
        s.secondaryContainer,
      ),
      'onPrimaryContainer/primaryContainer': (
        s.onPrimaryContainer,
        s.primaryContainer,
      ),
      'onError/error': (s.onError, s.error),
      'error/surface': (s.error, s.surface),
      'onInverseSurface/inverseSurface (snackbar)': (
        s.onInverseSurface,
        s.inverseSurface,
      ),
      'inkSecondary/surface': (c.inkSecondary, s.surface),
      'onChoiceSelected/choiceSelected': (c.onChoiceSelected, c.choiceSelected),
      'onCueMarker/cueMarker': (c.onCueMarker, c.cueMarker),
      'cueMarkerText/surface': (c.cueMarkerText, s.surface),
      'onCamera/camera': (c.onCamera, c.camera),
      'onCameraMuted/camera': (c.onCameraMuted, c.camera),
      'devOnWarning/devWarning': (c.dev.onWarning, c.dev.warning),
      'devOnRecording/devRecording': (c.dev.onRecording, c.dev.recording),
      'appBar title': (
        theme.appBarTheme.foregroundColor!,
        theme.appBarTheme.backgroundColor!,
      ),
    };
    for (final MapEntry(key: what, value: (fg, bg)) in text.entries) {
      expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: what);
    }
    final graphics = {
      'outline (control borders)/surface': (s.outline, s.surface),
      'cueMarkerLine/surface': (c.cueMarkerLine, s.surface),
      'overlayLine/camera': (c.overlayLine, c.camera),
      'overlayReached/camera': (c.overlayReached, c.camera),
      'skeleton highlight/camera': (c.skeleton.highlight, c.camera),
    };
    for (final MapEntry(key: what, value: (fg, bg)) in graphics.entries) {
      expect(contrast(fg, bg), greaterThanOrEqualTo(3), reason: what);
    }
  });

  test('the error role is not a hue (no red anywhere, principle 1)', () {
    final e = buildAppTheme().colorScheme.error;
    expect(HSVColor.fromColor(e).saturation, lessThan(0.2));
  });

  test('form-cue roles are amber, never red or green (principle 1)', () {
    final c = buildAppTheme().extension<CoachColors>()!;
    for (final color in [c.cueMarker, c.cueMarkerLine, c.cueMarkerText]) {
      final hue = HSVColor.fromColor(color).hue;
      expect(hue, inInclusiveRange(25, 50), reason: '$color');
    }
  });
}
