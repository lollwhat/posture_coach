/// The app's [ThemeData] for visual design v2 (D54), which replaced B3
/// (D45). Light only; the live coaching screen keeps its dark colours.
library;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// Colour roles Material's [ColorScheme] has no slot for. Read with
/// `CoachColors.of(context)`.
@immutable
class CoachColors extends ThemeExtension<CoachColors> {
  const CoachColors({
    required this.detailPage,
    required this.row,
    required this.accent,
    required this.onAccent,
    required this.accentTint,
    required this.line,
    required this.divider,
    required this.dividerStrong,
    required this.muted,
    required this.action,
    required this.onAction,
    required this.tabBar,
    required this.tabBarEdge,
    required this.onTabBar,
    required this.figure,
    required this.figureFar,
    required this.scrim,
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

  /// Ground of a detail page (the exercise screen).
  final Color detailPage;

  /// Borderless grey rows and the secondary button.
  final Color row;

  /// Progress, selection and today, with [onAccent] on top.
  final Color accent;
  final Color onAccent;

  /// Behind the one large figure on a screen, and the hero panel.
  final Color accentTint;

  /// Decorative lines (chevron circles, sheet handle).
  final Color line;

  /// Dividers inside a white card, and on a grey panel.
  final Color divider;
  final Color dividerStrong;

  /// Third-level text, on the page ground only.
  final Color muted;

  /// The black main button, with [onAction] on top.
  final Color action;
  final Color onAction;

  /// The floating tab bar, its 1 px edge and its unselected labels (D55).
  final Color tabBar;
  final Color tabBarEdge;
  final Color onTabBar;

  /// Pose figure limbs, and the far limb of a side view.
  final Color figure;
  final Color figureFar;

  /// Behind a bottom sheet.
  final Color scrim;

  /// Older role names, kept for screens not yet restyled: [row].
  final Color surfaceMuted;

  /// Second-level text (B3 name): [D54.secondary].
  final Color inkSecondary;

  /// Borders of tappable controls (B3 name): [D54.controlLine].
  final Color outlineStrong;

  /// A selected choice: the accent, always with a tick.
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

  static const d54 = CoachColors(
    detailPage: D54.detailPage,
    row: D54.row,
    accent: D54.accent,
    onAccent: D54.onAccent,
    accentTint: D54.accentTint,
    line: D54.line,
    divider: D54.divider,
    dividerStrong: D54.dividerStrong,
    muted: D54.muted,
    action: D54.action,
    onAction: D54.onAction,
    tabBar: D54.tabBar,
    tabBarEdge: D54.tabBarEdge,
    onTabBar: D54.onTabBar,
    figure: D54.figure,
    figureFar: D54.figureFar,
    scrim: D54.scrim,
    surfaceMuted: D54.row,
    inkSecondary: D54.secondary,
    outlineStrong: D54.controlLine,
    choiceSelected: D54.accent,
    onChoiceSelected: D54.onAccent,
    cueMarker: D54.cueMarker,
    onCueMarker: D54.onCueMarker,
    cueMarkerLine: D54.cueMarkerLine,
    cueMarkerText: D54.cueMarkerText,
    camera: D54.camera,
    onCamera: D54.onCamera,
    onCameraMuted: D54.onCameraMuted,
    overlayLine: D54.overlayLine,
    overlayReached: D54.overlayReached,
    // Live skeleton (developer's decision, 6 Dec, M11 PR 2): white bones, teal
    // landmarks on a dark fill, and the FC-4 ring in amber, the form-cue
    // colour; the ring is larger than a landmark, so it differs in shape
    // as well.
    skeleton: SkeletonPalette(
      left: D54.onCamera,
      right: D54.onCamera,
      midline: D54.onCamera,
      landmark: D54.overlayLine,
      landmarkFill: D54.camera,
      highlight: D54.cueMarker,
    ),
    dev: DevPalette(),
  );

  /// The theme's roles, or D54's when no theme carries them (e.g. a widget
  /// test that pumps a bare [MaterialApp]).
  static CoachColors of(BuildContext context) =>
      Theme.of(context).extension<CoachColors>() ?? d54;

  @override
  CoachColors copyWith() => this;

  @override
  CoachColors lerp(CoachColors? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

/// Skeleton colours on the camera screen. Coaching uses one bone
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
    highlight: D54.overlayLine,
  );
}

const _colorScheme = ColorScheme(
  brightness: Brightness.light,
  // Blue for progress and selection (rings, bars, switches). The black main
  // button is set on the button themes, not through primary.
  primary: D54.accent,
  onPrimary: D54.onAccent,
  primaryContainer: D54.accentTint,
  onPrimaryContainer: D54.ink,
  secondary: D54.action,
  onSecondary: D54.onAction,
  secondaryContainer: D54.row,
  onSecondaryContainer: D54.ink,
  tertiary: D54.action,
  onTertiary: D54.onAction,
  error: D54.error,
  onError: D54.onError,
  errorContainer: D54.row,
  onErrorContainer: D54.ink,
  surface: D54.page,
  onSurface: D54.ink,
  onSurfaceVariant: D54.secondary,
  surfaceDim: D54.detailPage,
  surfaceBright: D54.page,
  surfaceContainerLowest: D54.surface,
  surfaceContainerLow: D54.surface,
  surfaceContainer: D54.surface,
  surfaceContainerHigh: D54.surface,
  surfaceContainerHighest: D54.row,
  outline: D54.controlLine,
  outlineVariant: D54.dividerStrong,
  shadow: D54.ink,
  scrim: D54.scrim,
  inverseSurface: D54.ink,
  onInverseSurface: D54.page,
  inversePrimary: D54.accentTint,
  surfaceTint: D54.page,
);

/// Tabular figures on every style, so counts, doses and clocks line up and
/// do not jump as they change (D54; Manrope has them, checked in U2).
const _tabular = [FontFeature.tabularFigures()];

/// A Manrope style (D56). Manrope is a variable font, so the weight is also
/// set on its weight axis: with one asset for every weight, the axis is what
/// draws it.
TextStyle _style(
  double size,
  FontWeight weight, {
  double tracking = 0,
  double? height,
  Color color = D54.ink,
}) => TextStyle(
  fontFamily: Fonts.manrope,
  fontSize: size,
  fontWeight: weight,
  letterSpacing: tracking * size,
  height: height,
  color: color,
  fontFeatures: _tabular,
  fontVariations: [FontVariation.weight(weight.value.toDouble())],
);

/// Changing only `fontWeight` on a Manrope style is not enough: the
/// weight axis would keep the old value and the text would not get heavier
/// (fyp-reviewer, U2). Use [WeightedTextStyle.withWeight] instead.
extension WeightedTextStyle on TextStyle {
  /// This style at [weight], on both `fontWeight` and the weight axis.
  TextStyle withWeight(FontWeight weight) => copyWith(
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
  );
}

/// The type scale (D54 mockups, in Manrope since D56). Headings at weight
/// 500; no uppercase headings. Names and notes use [SerifText].
final _textTheme = TextTheme(
  // Live rep count and big clocks.
  displayLarge: _style(72, FontWeight.w400, height: 1),
  displayMedium: _style(56, FontWeight.w400, height: 1),
  displaySmall: _style(36, FontWeight.w400, tracking: -0.02),
  headlineLarge: _style(32, FontWeight.w400, height: 36 / 32),
  // Tab page titles: "Thursday", "Exercises", "History".
  headlineMedium: _style(28, FontWeight.w500, tracking: -0.01, height: 36 / 28),
  headlineSmall: _style(24, FontWeight.w500, tracking: -0.01, height: 1.25),
  titleLarge: _style(20, FontWeight.w500),
  // The dose line: "1 × 10 · 30 s rest".
  titleMedium: _style(17, FontWeight.w500),
  // Section headings: "Presets", "My routines".
  titleSmall: _style(15, FontWeight.w500),
  bodyLarge: _style(16, FontWeight.w400, height: 1.4),
  bodyMedium: _style(15, FontWeight.w400, height: 1.4),
  bodySmall: _style(13, FontWeight.w400, height: 1.35, color: D54.secondary),
  // Buttons.
  labelLarge: _style(15, FontWeight.w500),
  // Chips, toggles, small buttons (mockups 14; 13 keeps the live screen's
  // large-text layout, which uses it, as it was).
  labelMedium: _style(13, FontWeight.w500),
  // Tab bar labels and small captions.
  labelSmall: _style(12, FontWeight.w400, color: D54.secondary),
);

/// A name or note style (D56): Manrope, names at 600 with tight letter
/// spacing, notes at 400. Kept under its D54 name so the widgets that use
/// [SerifText] need no change.
TextStyle serifStyle(
  double size, {
  double? height,
  FontWeight weight = FontWeight.w600,
  double tracking = -0.02,
}) => _style(size, weight, tracking: tracking, height: height);

/// Styles for exercise and routine names and for notes. D54 drew them in a
/// serif; since D56 they are Manrope, names at weight 600 with tight letter
/// spacing and the note at 400. Read with `SerifText.of(context)`.
@immutable
class SerifText extends ThemeExtension<SerifText> {
  const SerifText({
    required this.nameDisplay,
    required this.nameLarge,
    required this.nameMedium,
    required this.nameSmall,
    required this.item,
    required this.itemSmall,
    required this.note,
  });

  /// The change-over's "Up next" name (36).
  final TextStyle nameDisplay;

  /// A screen's own name: exercise screen, routine summary (32).
  final TextStyle nameLarge;

  /// The routine card on Home (26).
  final TextStyle nameMedium;

  /// Sheet titles: "Squat dose" (24).
  final TextStyle nameSmall;

  /// Names in list rows (17).
  final TextStyle item;

  /// Names in rows inside a card (15).
  final TextStyle itemSmall;

  /// Notes, such as the stop note (16).
  final TextStyle note;

  static final d54 = SerifText(
    nameDisplay: serifStyle(36, height: 40 / 36),
    nameLarge: serifStyle(32, height: 36 / 32),
    nameMedium: serifStyle(26, height: 30 / 26),
    nameSmall: serifStyle(24, height: 30 / 24),
    item: serifStyle(17, height: 22 / 17),
    itemSmall: serifStyle(15, height: 20 / 15),
    note: serifStyle(16, height: 22 / 16, weight: FontWeight.w400, tracking: 0),
  );

  static SerifText of(BuildContext context) =>
      Theme.of(context).extension<SerifText>() ?? d54;

  @override
  SerifText copyWith() => this;

  @override
  SerifText lerp(SerifText? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

const _pill = StadiumBorder();

/// Visual design v2 (D54).
ThemeData buildAppTheme() {
  final text = _textTheme;
  return ThemeData(
    useMaterial3: true,
    colorScheme: _colorScheme,
    fontFamily: Fonts.manrope,
    textTheme: text,
    scaffoldBackgroundColor: D54.page,
    canvasColor: D54.page,
    dividerColor: D54.dividerStrong,
    extensions: [CoachColors.d54, SerifText.d54],
    appBarTheme: AppBarTheme(
      backgroundColor: D54.page,
      foregroundColor: D54.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: D54.page,
      centerTitle: false,
      titleTextStyle: text.titleMedium,
    ),
    iconTheme: const IconThemeData(color: D54.ink, size: Sizes.icon),
    // The black main button.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: D54.action,
        foregroundColor: D54.onAction,
        shape: _pill,
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.screen,
          vertical: Spacing.m,
        ),
        textStyle: text.labelLarge,
        iconSize: Sizes.icon,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: _pill,
        foregroundColor: D54.ink,
        backgroundColor: D54.surface,
        side: const BorderSide(color: D54.controlLine),
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.l,
          vertical: Spacing.m,
        ),
        textStyle: text.labelMedium,
        iconSize: Sizes.icon,
      ),
    ),
    // Quiet text actions: Reset, See all.
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: _pill,
        foregroundColor: D54.secondary,
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
        textStyle: text.labelMedium?.copyWith(fontWeight: FontWeight.w400),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        shape: _pill,
        elevation: 0,
        backgroundColor: D54.row,
        foregroundColor: D54.ink,
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: D54.ink,
        iconSize: Sizes.icon,
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
      ),
    ),
    cardTheme: const CardThemeData(
      color: D54.surface,
      surfaceTintColor: D54.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      // A thin edge until U2, R4 and R5 restyle the screens that still use
      // Card on the white page; D54's own cards sit on the detail page.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.card)),
        side: BorderSide(color: D54.dividerStrong),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: _pill,
      side: BorderSide.none,
      backgroundColor: D54.row,
      selectedColor: D54.accent,
      checkmarkColor: D54.onAccent,
      labelStyle: text.labelMedium?.copyWith(fontWeight: FontWeight.w400),
      secondaryLabelStyle: text.labelMedium?.copyWith(color: D54.onAccent),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: D54.surface,
      surfaceTintColor: D54.surface,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.large)),
      ),
      titleTextStyle: text.headlineSmall,
      contentTextStyle: text.bodyMedium,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: D54.surface,
      surfaceTintColor: D54.surface,
      modalBackgroundColor: D54.surface,
      modalBarrierColor: D54.scrim,
      elevation: 0,
      modalElevation: 0,
      showDragHandle: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.large)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: D54.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: D54.page),
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.row)),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: D54.dividerStrong,
      thickness: Strokes.outline,
      space: Strokes.outline,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: D54.ink,
      textColor: D54.ink,
      titleTextStyle: text.bodyLarge,
      subtitleTextStyle: text.bodySmall,
      minVerticalPadding: Spacing.m,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: D54.accent,
      linearTrackColor: D54.dividerStrong,
      circularTrackColor: D54.dividerStrong,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.row)),
      ),
    ),
  );
}
