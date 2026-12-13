/// Design tokens for visual design v2 (D54, `docs/visual-design-spec.md`
/// section 8), which replaced B3 · Day Session (D45).
///
/// This is the only file in the app that writes colour values. Widgets read
/// them through `Theme.of(context)` ([ColorScheme]) and the [CoachColors]
/// extension in `app_theme.dart`; the guard in
/// `test/architecture/colour_literal_guard_test.dart` keeps colour literals
/// out of the rest of `lib/`.
library;

import 'package:flutter/animation.dart';

/// D54 colour values: monochrome with one blue accent. Light only; the live
/// coaching screen keeps its dark camera colours.
abstract final class D54 {
  // Surfaces.
  /// Page ground: tab pages, summaries, sheets.
  static const page = Color(0xFFFFFFFF);

  /// Ground of a detail page (the exercise screen), with white cards on it.
  static const detailPage = Color(0xFFF3F6FA);

  /// Borderless grey rows, the secondary button and figure tiles' rows.
  static const row = Color(0xFFF2F5FA);

  /// Cards on [detailPage], figure tiles on [row], sheets.
  static const surface = Color(0xFFFFFFFF);

  // Lines.
  /// Decorative lines: chevron circles, the sheet handle.
  static const line = Color(0xFFD2DAE8);

  /// Dividers between rows inside a card.
  static const divider = Color(0xFFE8EDF5);

  /// Dividers between rows on a grey panel.
  static const dividerStrong = Color(0xFFDFE5EF);

  /// Borders of tappable controls (stepper buttons, outlined buttons). The
  /// mockups draw `#C9CDD3` and `#D5D8DD` (about 1.5:1 on white); darkened
  /// so control boundaries reach 3:1 on every ground (WCAG 1.4.11, NF-8),
  /// developer's decision for U1, 8 Dec.
  static const controlLine = Color(0xFF78869D);

  // Text.
  static const ink = Color(0xFF111B31);
  static const secondary = Color(0xFF505E74);

  /// Third-level text on [page]. On grey rows and the
  /// detail page use [secondary].
  static const muted = Color(0xFF626F84);

  // Accent: progress, selection and today.
  static const accent = Color(0xFF2354CE);
  static const onAccent = Color(0xFFFFFFFF);

  /// Tint behind the one large figure on a screen and the hero panel.
  static const accentTint = Color(0xFFE6EFFF);

  // Main action: solid ink button.
  static const action = ink;
  static const onAction = Color(0xFFFFFFFF);

  // Floating tab bar: white with a hairline edge (D55, amends D54's black
  // bar).
  static const tabBar = Color(0xFFFFFFFF);

  /// The tab bar's 1 px edge. Decorative: the tabs' labels and the
  /// selected pill carry the meaning, so it needs no contrast minimum.
  static const tabBarEdge = dividerStrong;

  /// Unselected tab label and icon on [tabBar] (ink, weight 400, D55).
  static const onTabBar = ink;

  // Pose figure (U1).
  static const figure = ink;

  /// The far limb of a side-view figure. Decorative: the figure is an
  /// image with a text label, so this grey needs no contrast minimum.
  static const figureFar = Color(0xFF8696B1);

  /// Behind a bottom sheet: ink at 40 %.
  static const scrim = Color(0x66111B31);

  // Form-cue marker: never an error or a grade (principle 1). Kept from B3.
  static const cueMarker = Color(0xFFF5A524); // fills
  static const onCueMarker = Color(0xFF0D0D0F);

  /// Dashed outlines and charts. On white only (3:1 there, 2.9:1 on [row]).
  static const cueMarkerLine = Color(0xFFD97706);
  static const cueMarkerText = Color(0xFFB45309); // text on white

  // Live camera screen and privacy cover (M11). Kept from B3.
  static const camera = Color(0xFF121212);
  static const onCamera = Color(0xFFFFFFFF);
  static const onCameraMuted = Color(0xFFA1A1AA);

  /// Target guide, landmarks, rep ring and privacy switch on the camera
  /// screen.
  static const overlayLine = Color(0xFF3AAFCB);

  /// Reached state of the target guide: the same colour as [overlayLine];
  /// reaching is shown by [Strokes.overlayReached], a tick (M11) and, since
  /// target mode (D61), markers that fill and grow; never by colour alone
  /// (developer's decision for V1).
  static const overlayReached = overlayLine;

  /// Saving or loading failures only, never the user's form. Near-black
  /// (B3's value, a neutral grey-black): an error is told apart by its icon
  /// and wording, not by a hue, so the app has no red anywhere (developer's
  /// decision for V1).
  static const error = Color(0xFF18181B);
  static const onError = Color(0xFFFFFFFF);
}

/// Dev-only colours: the pose spike, the debug-thresholds banner and the
/// build-flag recording mode (D10). Never used by normal-build screens. The
/// skeleton side colours stay on the dev screens so mirroring can still be
/// checked there (raising the left arm must move an orange limb); the live
/// coaching skeleton is white and teal (M11 PR 2).
abstract final class DevColors {
  static const skeletonLeft = Color(0xFFFF9800);
  static const skeletonRight = Color(0xFF40C4FF);
  static const skeletonMid = Color(0xFFFFFFFF);

  /// "DEBUG THRESHOLDS" banner.
  static const warning = Color(0xFF7B1FA2);
  static const onWarning = Color(0xFFFFFFFF);

  /// Recording mode: recording in progress, and idle or attention states.
  static const recording = Color(0xFFC62828);
  static const onRecording = Color(0xFFFFFFFF);
  static const recordingIdle = Color(0xFFFFC107);
  static const recordingIdleStrong = Color(0xFFFF8F00);
  static const onRecordingIdle = Color(0xFF0D0D0F);
  static const recordingOk = Color(0xFF69F0AE);
  static const panel = Color(0xFF424242);
  static const panelDark = Color(0xFF212121);
}

/// Font families bundled under `assets/fonts/` (SIL Open Font License).
abstract final class Fonts {
  /// Every text style (D56, replacing D54's Inter and Newsreader): Google
  /// Fonts' Manrope variable font (weight axis 200 to 800), with tabular
  /// figures on every style.
  static const manrope = 'Manrope';
}

/// 4 pt grid.
abstract final class Spacing {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 24.0;

  /// Padding at the edges of a screen.
  static const screen = 20.0;
}

/// Corner radii (D54). Buttons and chips are fully round ([StadiumBorder]).
abstract final class Radii {
  /// Figure tiles inside a row.
  static const tile = 12.0;

  /// Grey list rows.
  static const row = 16.0;

  /// Cards and grey panels.
  static const card = 20.0;

  /// Bottom sheets' top corners, the demonstration frame and dialogs.
  static const large = 28.0;
}

abstract final class Strokes {
  static const outline = 1.0;

  /// Icon stroke in the mockups (1.5 px at 18 px). Material Icons are
  /// filled glyphs; this is the weight to use with a stroked icon set.
  static const icon = 1.5;

  /// Dashed outline of a rep with a form cue.
  static const cueDash = 1.5;

  static const overlay = 5.0;
  static const overlayReached = 8.0;
}

abstract final class Sizes {
  /// Below this width, a smaller illustration leaves room for the name.
  static const regularPhoneWidth = 375.0;

  /// Main and secondary buttons (mockups: 52).
  static const primaryButtonHeight = 52.0;

  /// Icons in rows, buttons and the tab bar (D54).
  static const icon = 18.0;

  /// Floating tab bar height and its gap from the screen edges.
  static const tabBarHeight = 64.0;
  static const tabBarInset = Spacing.screen;

  /// 44 pt for iOS, 48 for Android (NF-12): the larger of the two.
  static const minTapTarget = 48.0;
  static const tabIcon = 22.0;
  static const iconTile = 52.0;
}

abstract final class Motion {
  /// Expand and collapse; none when reduce-motion is on.
  static const expand = Duration(milliseconds: 200);
  static const expandCurve = Curves.easeOut;

  /// Target mode's burst when a rep reaches the target (D61): a flash and
  /// an expanding ring; none when reduce-motion is on.
  static const targetBurst = Duration(milliseconds: 450);
  static const targetBurstCurve = Curves.easeOut;
}

/// A foreground/background pair the theme uses, with the contrast it must
/// reach. Checked by `test/app/theme/contrast_test.dart`.
class ContrastPair {
  const ContrastPair(this.name, this.foreground, this.background, this.min);

  final String name;
  final Color foreground;
  final Color background;

  /// 4.5 for text, 3 for lines and shapes that carry meaning (WCAG 1.4.11).
  final double min;
}

const _text = 4.5;
const _graphic = 3.0;

/// Every text/background pair the theme uses, and the graphic pairs that
/// carry meaning. Add a pair here when a widget puts a new combination on
/// screen.
const contrastPairs = <ContrastPair>[
  // Text on every ground (NF-14).
  ContrastPair('ink/page', D54.ink, D54.page, _text),
  ContrastPair('ink/detailPage', D54.ink, D54.detailPage, _text),
  ContrastPair('ink/row', D54.ink, D54.row, _text),
  ContrastPair('ink/accentTint', D54.ink, D54.accentTint, _text),
  ContrastPair('secondary/page', D54.secondary, D54.page, _text),
  ContrastPair('secondary/detailPage', D54.secondary, D54.detailPage, _text),
  ContrastPair('secondary/row', D54.secondary, D54.row, _text),
  ContrastPair('secondary/accentTint', D54.secondary, D54.accentTint, _text),
  // Muted text is used on the page ground only.
  ContrastPair('muted/page', D54.muted, D54.page, _text),
  ContrastPair('onAccent/accent', D54.onAccent, D54.accent, _text),
  // Blue labels: the Change and New chips, today in the week strip.
  ContrastPair('accent/row', D54.accent, D54.row, _text),
  ContrastPair('accent/page', D54.accent, D54.page, _text),
  ContrastPair('accent/accentTint', D54.accent, D54.accentTint, _text),
  ContrastPair('accent/surface', D54.accent, D54.surface, _text),
  ContrastPair('onAction/action', D54.onAction, D54.action, _text),
  // Tab bar (D55): ink labels on the white bar, white on the blue pill.
  ContrastPair('onTabBar/tabBar', D54.onTabBar, D54.tabBar, _text),
  ContrastPair(
    'onAccent/accent (selected tab)',
    D54.onAccent,
    D54.accent,
    _text,
  ),
  ContrastPair('onCueMarker/cueMarker', D54.onCueMarker, D54.cueMarker, _text),
  ContrastPair('cueMarkerText/page', D54.cueMarkerText, D54.page, _text),
  ContrastPair('cueMarkerText/row', D54.cueMarkerText, D54.row, _text),
  ContrastPair(
    'cueMarkerText/detailPage',
    D54.cueMarkerText,
    D54.detailPage,
    _text,
  ),
  ContrastPair('onCamera/camera', D54.onCamera, D54.camera, _text),
  ContrastPair('onCameraMuted/camera', D54.onCameraMuted, D54.camera, _text),
  // Privacy toggle on (M11): camera-colour label on the teal fill.
  ContrastPair('camera/overlayLine', D54.camera, D54.overlayLine, _text),
  ContrastPair('onError/error', D54.onError, D54.error, _text),
  ContrastPair('error/page', D54.error, D54.page, _text),
  ContrastPair('error/detailPage', D54.error, D54.detailPage, _text),
  // Graphics that carry meaning (3:1).
  ContrastPair('accent/page (progress, reps)', D54.accent, D54.page, _graphic),
  ContrastPair('accent/row (progress, reps)', D54.accent, D54.row, _graphic),
  ContrastPair('cueMarkerLine/page', D54.cueMarkerLine, D54.page, _graphic),
  // Not on grey rows: #D97706 on #F2F5FA is 2.9:1. Dashed cue outlines sit
  // on white (a white inset on a grey panel, as History's mockup draws).
  ContrastPair('figure/accentTint', D54.figure, D54.accentTint, _graphic),
  ContrastPair('figure/surface', D54.figure, D54.surface, _graphic),
  ContrastPair(
    'accent/tabBar (selected tab)',
    D54.accent,
    D54.tabBar,
    _graphic,
  ),
  ContrastPair('overlayLine/camera', D54.overlayLine, D54.camera, _graphic),
  // Live skeleton (M11 PR 2): white bones; FC-4 joint ring in amber.
  ContrastPair(
    'onCamera/camera (skeleton)',
    D54.onCamera,
    D54.camera,
    _graphic,
  ),
  ContrastPair(
    'cueMarker/camera (FC-4 ring)',
    D54.cueMarker,
    D54.camera,
    _graphic,
  ),
  // Borders of tappable controls.
  ContrastPair('controlLine/page', D54.controlLine, D54.page, _graphic),
  ContrastPair(
    'controlLine/detailPage',
    D54.controlLine,
    D54.detailPage,
    _graphic,
  ),
  ContrastPair(
    'controlLine/accentTint',
    D54.controlLine,
    D54.accentTint,
    _graphic,
  ),
  ContrastPair('controlLine/row', D54.controlLine, D54.row, _graphic),
  // Dev-only screens, text on their banners.
  ContrastPair(
    'dev onWarning/warning',
    DevColors.onWarning,
    DevColors.warning,
    _text,
  ),
  ContrastPair(
    'dev onRecording/recording',
    DevColors.onRecording,
    DevColors.recording,
    _text,
  ),
  ContrastPair(
    'dev onRecordingIdle/recordingIdle',
    DevColors.onRecordingIdle,
    DevColors.recordingIdle,
    _text,
  ),
  ContrastPair(
    'dev onRecordingIdle/recordingIdleStrong',
    DevColors.onRecordingIdle,
    DevColors.recordingIdleStrong,
    _text,
  ),
  ContrastPair('dev onCamera/panel', D54.onCamera, DevColors.panel, _text),
  ContrastPair(
    'dev onCamera/panelDark',
    D54.onCamera,
    DevColors.panelDark,
    _text,
  ),
  ContrastPair(
    'dev recordingOk/camera',
    DevColors.recordingOk,
    D54.camera,
    _text,
  ),
  ContrastPair(
    'dev recordingIdle/camera',
    DevColors.recordingIdle,
    D54.camera,
    _text,
  ),
];
