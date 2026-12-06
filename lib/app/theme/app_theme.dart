/// The app's [ThemeData] for direction B3 (D45). Light only for now.
library;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// Colour roles Material's [ColorScheme] has no slot for. Read with
/// `CoachColors.of(context)`.
@immutable
class CoachColors extends ThemeExtension<CoachColors> {
  const CoachColors({
    required this.surfaceMuted,
    required this.inkSecondary,
    required this.outlineStrong,
    required this.choiceSelected,
    required this.onChoiceSelected,
    required this.cueMarker,
    required this.onCueMarker,
    required this.cueMarkerLine,
    required this.cueMarkerText,
    required this.camera,
    required this.onCamera,
    required this.onCameraMuted,
    required this.overlayLine,
    required this.overlayReached,
    required this.skeleton,
    required this.dev,
  });

  final Color surfaceMuted;
  final Color inkSecondary;
  final Color outlineStrong;
  final Color choiceSelected;
  final Color onChoiceSelected;

  /// Form-cue marker: fills with [onCueMarker] on top, never errors.
  final Color cueMarker;
  final Color onCueMarker;

  /// Dashed outlines and chart parts for reps with a form cue.
  final Color cueMarkerLine;

  /// Text naming a form cue, on white or the ground.
  final Color cueMarkerText;

  /// Live screen ground and privacy cover, and text on it.
  final Color camera;
  final Color onCamera;
  final Color onCameraMuted;
  final Color overlayLine;
  final Color overlayReached;

  final SkeletonPalette skeleton;
  final DevPalette dev;

  static const b3 = CoachColors(
    surfaceMuted: B3.surfaceMuted,
    inkSecondary: B3.inkSecondary,
    outlineStrong: B3.outlineStrong,
    choiceSelected: B3.choiceSelected,
    onChoiceSelected: B3.onChoiceSelected,
    cueMarker: B3.cueMarker,
    onCueMarker: B3.onCueMarker,
    cueMarkerLine: B3.cueMarkerLine,
    cueMarkerText: B3.cueMarkerText,
    camera: B3.camera,
    onCamera: B3.onCamera,
    onCameraMuted: B3.onCameraMuted,
    overlayLine: B3.overlayLine,
    overlayReached: B3.overlayReached,
    // B3 look (developer's decision, 6 Dec, M11 PR 2): white bones, teal
    // landmarks on a dark fill, and the FC-4 ring in amber, the form-cue
    // colour; the ring is larger than a landmark, so it differs in shape
    // as well.
    skeleton: SkeletonPalette(
      left: B3.onCamera,
      right: B3.onCamera,
      midline: B3.onCamera,
      landmark: B3.overlayLine,
      landmarkFill: B3.camera,
      highlight: B3.cueMarker,
    ),
    dev: DevPalette(),
  );

  /// The theme's roles, or B3's when no theme carries them (e.g. a widget
  /// test that pumps a bare [MaterialApp]).
  static CoachColors of(BuildContext context) =>
      Theme.of(context).extension<CoachColors>() ?? b3;

  @override
  CoachColors copyWith() => this;

  @override
  CoachColors lerp(CoachColors? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

/// Skeleton colours on the camera screen. Coaching uses B3's (one bone
/// colour, teal landmarks); the dev screens use [DevPalette.skeleton], with
/// a colour per side for checking mirroring.
@immutable
class SkeletonPalette {
  const SkeletonPalette({
    required this.left,
    required this.right,
    required this.midline,
    required this.highlight,
    this.landmark,
    this.landmarkFill,
  });

  /// Bones and, when [landmark] is null, landmarks: the user's anatomical
  /// left, right, and bones that join the two sides.
  final Color left;
  final Color right;
  final Color midline;

  /// One colour for every landmark's outline, or null to colour landmarks
  /// by side.
  final Color? landmark;

  /// Inside of a landmark drawn with [landmark]; null for a filled dot.
  final Color? landmarkFill;

  /// Ring on joints a form cue points at (FC-4).
  final Color highlight;
}

/// Dev-only colours (pose spike, debug banner, recording mode, D10).
@immutable
class DevPalette {
  const DevPalette();

  Color get warning => DevColors.warning;
  Color get onWarning => DevColors.onWarning;
  Color get recording => DevColors.recording;
  Color get onRecording => DevColors.onRecording;
  Color get recordingIdle => DevColors.recordingIdle;
  Color get recordingIdleStrong => DevColors.recordingIdleStrong;
  Color get onRecordingIdle => DevColors.onRecordingIdle;
  Color get recordingOk => DevColors.recordingOk;
  Color get panel => DevColors.panel;
  Color get panelDark => DevColors.panelDark;

  /// Skeleton for the pose spike and recording mode: a colour per side, so
  /// mirroring can be checked (raising the left arm moves an orange limb).
  SkeletonPalette get skeleton => const SkeletonPalette(
    left: DevColors.skeletonLeft,
    right: DevColors.skeletonRight,
    midline: DevColors.skeletonMid,
    highlight: B3.overlayLine,
  );
}

const _colorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: B3.primary,
  onPrimary: B3.onPrimary,
  // Set-offer card: B3 draws it as a white card with an outline.
  primaryContainer: B3.surface,
  onPrimaryContainer: B3.ink,
  secondary: B3.choiceSelected,
  onSecondary: B3.onChoiceSelected,
  secondaryContainer: B3.outline,
  onSecondaryContainer: B3.ink,
  tertiary: B3.choiceSelected,
  onTertiary: B3.onChoiceSelected,
  error: B3.error,
  onError: B3.onError,
  errorContainer: B3.surface,
  onErrorContainer: B3.ink,
  surface: B3.surface,
  onSurface: B3.ink,
  onSurfaceVariant: B3.inkMuted,
  surfaceDim: B3.ground,
  surfaceBright: B3.surface,
  surfaceContainerLowest: B3.surface,
  surfaceContainerLow: B3.surface,
  surfaceContainer: B3.surface,
  surfaceContainerHigh: B3.surface,
  surfaceContainerHighest: B3.surfaceMuted,
  outline: B3.outlineStrong,
  outlineVariant: B3.outline,
  shadow: B3.ink,
  scrim: B3.ink,
  inverseSurface: B3.ink,
  onInverseSurface: B3.surface,
  inversePrimary: B3.overlayLine,
  surfaceTint: B3.surface,
);

TextStyle _style(
  double size,
  FontWeight weight, {
  double tracking = 0,
  double? height,
}) => TextStyle(
  fontFamily: Fonts.inter,
  fontSize: size,
  fontWeight: weight,
  letterSpacing: tracking * size,
  height: height,
  color: B3.ink,
);

/// Type scale (spec section 3). Headings at weight 500 with tight letter
/// spacing; no uppercase headings.
final _textTheme = TextTheme(
  // Live rep count: Space Grotesk 400.
  displayLarge: const TextStyle(
    fontFamily: Fonts.spaceGrotesk,
    fontSize: 72,
    fontWeight: FontWeight.w400,
    height: 1,
    color: B3.ink,
  ),
  displayMedium: const TextStyle(
    fontFamily: Fonts.spaceGrotesk,
    fontSize: 56,
    fontWeight: FontWeight.w400,
    height: 1,
    color: B3.ink,
  ),
  displaySmall: _style(36, FontWeight.w500, tracking: -0.03),
  headlineLarge: _style(32, FontWeight.w500, tracking: -0.03, height: 1.15),
  headlineMedium: _style(28, FontWeight.w500, tracking: -0.03, height: 1.15),
  headlineSmall: _style(24, FontWeight.w500, tracking: -0.02, height: 1.2),
  titleLarge: _style(20, FontWeight.w500, tracking: -0.02),
  titleMedium: _style(18, FontWeight.w500, tracking: -0.01),
  titleSmall: _style(15, FontWeight.w500),
  bodyLarge: _style(17, FontWeight.w500, height: 1.4),
  bodyMedium: _style(15, FontWeight.w400, height: 1.4),
  bodySmall: _style(
    13,
    FontWeight.w400,
    height: 1.4,
  ).copyWith(color: B3.inkMuted),
  labelLarge: _style(15, FontWeight.w600),
  labelMedium: _style(13, FontWeight.w500),
  // Overlines such as "Wall slide · Set 1 of 2" (uppercase allowed).
  labelSmall: _style(
    12,
    FontWeight.w600,
    tracking: 0.08,
  ).copyWith(color: B3.inkMuted),
);

const _pill = StadiumBorder();

/// B3 · Day Session, cleaner.
ThemeData buildAppTheme() {
  final text = _textTheme;
  return ThemeData(
    useMaterial3: true,
    colorScheme: _colorScheme,
    fontFamily: Fonts.inter,
    textTheme: text,
    scaffoldBackgroundColor: B3.ground,
    canvasColor: B3.ground,
    dividerColor: B3.outline,
    extensions: const [CoachColors.b3],
    appBarTheme: AppBarTheme(
      backgroundColor: B3.ground,
      foregroundColor: B3.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: B3.ground,
      centerTitle: false,
      titleTextStyle: text.titleMedium,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: _pill,
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.xl,
          vertical: Spacing.m,
        ),
        textStyle: text.labelLarge,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: _pill,
        foregroundColor: B3.ink,
        side: const BorderSide(color: B3.outlineStrong),
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.xl,
          vertical: Spacing.m,
        ),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: _pill,
        foregroundColor: B3.primary,
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
        textStyle: text.labelLarge,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        shape: _pill,
        elevation: 0,
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: B3.ink,
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
      ),
    ),
    cardTheme: const CardThemeData(
      color: B3.surface,
      surfaceTintColor: B3.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.card)),
        side: BorderSide(color: B3.outline),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: _pill,
      side: const BorderSide(color: B3.outlineStrong),
      backgroundColor: B3.surface,
      labelStyle: text.labelMedium?.copyWith(color: B3.inkSecondary),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: B3.surface,
      surfaceTintColor: B3.surface,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.large)),
      ),
      titleTextStyle: text.headlineSmall,
      contentTextStyle: text.bodyMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: B3.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: B3.surface),
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.tile)),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: B3.outline,
      thickness: Strokes.outline,
      space: Strokes.outline,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: B3.ink,
      textColor: B3.ink,
      titleTextStyle: text.bodyLarge,
      subtitleTextStyle: text.bodyMedium?.copyWith(color: B3.inkMuted),
      minVerticalPadding: Spacing.m,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: B3.primary,
      linearTrackColor: B3.outline,
      circularTrackColor: B3.outline,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.tile)),
      ),
    ),
  );
}
