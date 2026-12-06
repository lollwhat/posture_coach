/// Design tokens for direction B3 · Day Session, cleaner (D45,
/// `docs/visual-design-spec.md` section 3).
///
/// This is the only file in the app that writes colour values. Widgets read
/// them through `Theme.of(context)` ([ColorScheme]) and the [CoachColors]
/// extension in `app_theme.dart`; the guard in
/// `test/architecture/colour_literal_guard_test.dart` keeps colour literals
/// out of the rest of `lib/`.
library;

import 'package:flutter/animation.dart';

/// B3 colour values. Light mode only for now (D45); the B2 dark theme may
/// follow later (spec section 7).
abstract final class B3 {
  // Surfaces.
  static const ground = Color(0xFFF4F4F5);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFF4F4F5);

  /// Card borders and dividers (decorative).
  static const outline = Color(0xFFE4E4E7);

  /// Borders of tappable controls (outlined buttons, unselected choices,
  /// chips). B3 drew `#D4D4D8` (1.5:1 on white); darkened so control
  /// boundaries reach 3:1 on white and the ground (WCAG 1.4.11, the NF-8
  /// test), developer's decision for V1.
  static const outlineStrong = Color(0xFF8A8A92);

  // Text.
  static const ink = Color(0xFF18181B);
  static const inkMuted = Color(0xFF52525B);
  static const inkSecondary = Color(0xFF3F3F46);

  // Main action: Start, Done, summary ring, History bars.
  static const primary = Color(0xFF0E7490);
  static const onPrimary = Color(0xFFFFFFFF);

  // Selected choice and secondary pill buttons.
  static const choiceSelected = Color(0xFF18181B);
  static const onChoiceSelected = Color(0xFFFFFFFF);

  // Form-cue marker: never an error or a grade (principle 1).
  static const cueMarker = Color(0xFFF5A524); // fills
  static const onCueMarker = Color(0xFF0D0D0F);
  static const cueMarkerLine = Color(0xFFD97706); // dashed outlines, charts
  static const cueMarkerText = Color(0xFFB45309); // text on white

  // Live camera screen and privacy cover (M11).
  static const camera = Color(0xFF121212);
  static const onCamera = Color(0xFFFFFFFF);
  static const onCameraMuted = Color(0xFFA1A1AA);

  /// Target guide, landmarks, rep ring and privacy switch on the camera
  /// screen.
  static const overlayLine = Color(0xFF3AAFCB);

  /// Reached state of the target guide: the same colour as [overlayLine];
  /// reaching is shown by [Strokes.overlayReached] and a tick (M11), never
  /// by colour alone (developer's decision for V1).
  static const overlayReached = overlayLine;

  /// Saving or loading failures only, never the user's form. Near-black:
  /// an error is told apart by its icon and wording, not by a hue, so the
  /// app has no red anywhere (developer's decision for V1).
  static const error = Color(0xFF18181B);
  static const onError = Color(0xFFFFFFFF);
}

/// Dev-only colours: the pose spike, the debug-thresholds banner and the
/// build-flag recording mode (D10). Never used by normal-build screens. The
/// skeleton side colours stay on the dev screens so mirroring can still be
/// checked there (raising the left arm must move an orange limb); the live
/// coaching skeleton is B3's white and teal (M11 PR 2).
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
  /// All text.
  static const inter = 'Inter';

  /// The big numbers only: live rep count, summary ring.
  static const spaceGrotesk = 'Space Grotesk';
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

abstract final class Radii {
  static const tile = 18.0;
  static const card = 24.0;
  static const large = 28.0;
}

abstract final class Strokes {
  static const outline = 1.0;

  static const overlay = 5.0;
  static const overlayReached = 8.0;
}

abstract final class Sizes {
  static const primaryButtonHeight = 56.0;

  /// 44 pt for iOS, 48 for Android (NF-12): the larger of the two.
  static const minTapTarget = 48.0;
  static const iconTile = 52.0;
}

abstract final class Motion {
  /// Expand and collapse; none when reduce-motion is on.
  static const expand = Duration(milliseconds: 200);
  static const expandCurve = Curves.easeOut;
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
  ContrastPair('ink/ground', B3.ink, B3.ground, _text),
  ContrastPair('ink/surface', B3.ink, B3.surface, _text),
  ContrastPair('ink/surfaceMuted', B3.ink, B3.surfaceMuted, _text),
  ContrastPair('inkMuted/surface', B3.inkMuted, B3.surface, _text),
  ContrastPair('inkMuted/ground', B3.inkMuted, B3.ground, _text),
  ContrastPair('inkSecondary/surface', B3.inkSecondary, B3.surface, _text),
  ContrastPair('inkSecondary/ground', B3.inkSecondary, B3.ground, _text),
  ContrastPair('onPrimary/primary', B3.onPrimary, B3.primary, _text),
  ContrastPair('primary/ground (text buttons)', B3.primary, B3.ground, _text),
  ContrastPair('primary/surface (text buttons)', B3.primary, B3.surface, _text),
  ContrastPair(
    'onChoiceSelected/choiceSelected',
    B3.onChoiceSelected,
    B3.choiceSelected,
    _text,
  ),
  ContrastPair('onCueMarker/cueMarker', B3.onCueMarker, B3.cueMarker, _text),
  ContrastPair('cueMarkerText/surface', B3.cueMarkerText, B3.surface, _text),
  ContrastPair('cueMarkerText/ground', B3.cueMarkerText, B3.ground, _text),
  ContrastPair('onCamera/camera', B3.onCamera, B3.camera, _text),
  ContrastPair('onCameraMuted/camera', B3.onCameraMuted, B3.camera, _text),
  // Privacy toggle on (M11): camera-colour label on the teal fill.
  ContrastPair('camera/overlayLine', B3.camera, B3.overlayLine, _text),
  ContrastPair('onError/error', B3.onError, B3.error, _text),
  ContrastPair('error/ground', B3.error, B3.ground, _text),
  ContrastPair('error/surface', B3.error, B3.surface, _text),
  // Graphics that carry meaning.
  ContrastPair('cueMarkerLine/surface', B3.cueMarkerLine, B3.surface, _graphic),
  ContrastPair('primary/surface (rings)', B3.primary, B3.surface, _graphic),
  ContrastPair('overlayLine/camera', B3.overlayLine, B3.camera, _graphic),
  // Live skeleton (M11 PR 2): white bones; FC-4 joint ring in amber.
  ContrastPair('onCamera/camera (skeleton)', B3.onCamera, B3.camera, _graphic),
  ContrastPair(
    'cueMarker/camera (FC-4 ring)',
    B3.cueMarker,
    B3.camera,
    _graphic,
  ),
  ContrastPair('outlineStrong/surface', B3.outlineStrong, B3.surface, _graphic),
  ContrastPair('outlineStrong/ground', B3.outlineStrong, B3.ground, _graphic),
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
  ContrastPair('dev onCamera/panel', B3.onCamera, DevColors.panel, _text),
  ContrastPair(
    'dev onCamera/panelDark',
    B3.onCamera,
    DevColors.panelDark,
    _text,
  ),
  ContrastPair(
    'dev recordingOk/camera',
    DevColors.recordingOk,
    B3.camera,
    _text,
  ),
  ContrastPair(
    'dev recordingIdle/camera',
    DevColors.recordingIdle,
    B3.camera,
    _text,
  ),
];
