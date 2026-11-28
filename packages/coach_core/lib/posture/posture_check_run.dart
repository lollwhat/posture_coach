import '../coaching/measurement.dart';
import '../coaching/plausibility.dart';
import '../fixtures/recording_script.dart';
import '../pose/landmark_smoother.dart';
import '../pose/pose_frame.dart';
import 'posture_capture.dart';
import 'posture_measures.dart';
import 'posture_orientation.dart';

/// Why a capture of the user-facing posture check is retaken (HE-5, D31).
enum PostureRetakeReason {
  /// Most readable frames had the head below the hips: the phone is upside
  /// down, camera at the bottom (docs/progress.md known issues, 28 Nov).
  phoneUpsideDown,

  /// The frames could not be read as a side view with the chosen side
  /// nearest the camera: the depth check (D13) failed, or which way the
  /// person faces could not be told.
  notSideOn,

  /// The camera could not see the person, or a point the check needs
  /// (nose, near ear, shoulder or hip).
  notInPicture,
}

/// What one capture gave.
sealed class PostureCaptureOutcome {
  const PostureCaptureOutcome();
}

/// Both measures were readable; [result] joins the check.
final class PostureCaptureAccepted extends PostureCaptureOutcome {
  const PostureCaptureAccepted(this.result);
  final PostureCaptureResult result;
}

/// The capture gives no value and must be taken again.
final class PostureCaptureRetake extends PostureCaptureOutcome {
  const PostureCaptureRetake(this.reason);
  final PostureRetakeReason reason;
}

/// One timed capture of the posture check, fed raw detector frames.
///
/// Applies the same gates as the spike: a frame passes only if the
/// side-view depth check (D13) puts [nearSide] nearest the camera; passing
/// frames are smoothed (time-based EMA, [LandmarkSmoother]) and measured
/// by [PostureCapture]. Raw frames also go to an [OrientationTally], so an
/// upside-down phone is refused even when its frames would measure.
///
/// Holds per-frame values only in memory; nothing here is stored (NF-4).
final class PostureCaptureRun {
  PostureCaptureRun({
    required this.nearSide,
    Duration duration = const Duration(seconds: 3),
    LandmarkSmoother? smoother,
  }) : context = MeasureContext(view: CameraView.side, nearSide: nearSide),
       _smoother = smoother ?? LandmarkSmoother() {
    _capture = PostureCapture(context: context, duration: duration);
  }

  final Side nearSide;
  final MeasureContext context;
  final LandmarkSmoother _smoother;
  late final PostureCapture _capture;
  final _tally = OrientationTally();
  final Map<PostureFrameIssue, int> _issues = {};

  /// The latest smoothed, plausible frame, for an overlay; `null` when the
  /// latest frame did not pass the gate.
  PoseFrame? latestFrame;

  bool get isComplete => _capture.isComplete;

  /// Why frames in the capture gave no head angle or no shoulder position,
  /// with counts.
  Map<PostureFrameIssue, int> get issues => Map.unmodifiable(_issues);

  /// Adds the detector result [raw] captured at [at] (`null`: no pose).
  /// Returns [isComplete].
  bool add(Duration at, PoseFrame? raw) {
    if (_capture.isComplete) return true;
    final plausible =
        raw != null &&
        raw.landmarks.isNotEmpty &&
        isPlausibleSideView(raw, nearSide: nearSide);
    final smoothed = plausible ? _smoother.smooth(raw) : null;
    latestFrame = smoothed;
    final done = _capture.add(at, smoothed);
    if (!done) {
      _tally.add(raw);
      // Both measures, so a capture missing only the shoulder measure still
      // reports why.
      final measured =
          smoothed != null &&
          headAngle(smoothed, context) != null &&
          shoulderAheadOfHip(smoothed, context) != null;
      if (!measured) {
        final issue =
            postureFrameIssue(raw, context) ??
            PostureFrameIssue.facingUnreadable;
        _issues.update(issue, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return done;
  }

  /// The capture's outcome. Meaningful once [isComplete].
  PostureCaptureOutcome outcome() {
    if (_tally.upsideDown) {
      return const PostureCaptureRetake(PostureRetakeReason.phoneUpsideDown);
    }
    final result = _capture.result();
    if (result.headAngle.usable && result.shoulderAheadOfHip.usable) {
      return PostureCaptureAccepted(result);
    }
    var sideOn = 0;
    var picture = 0;
    for (final MapEntry(key: issue, value: n) in _issues.entries) {
      switch (issue) {
        case PostureFrameIssue.depthUnknown ||
            PostureFrameIssue.depthOtherSide ||
            PostureFrameIssue.facingUnreadable:
          sideOn += n;
        case PostureFrameIssue.noPose ||
            PostureFrameIssue.noseMissing ||
            PostureFrameIssue.nearEarMissing ||
            PostureFrameIssue.nearShoulderMissing ||
            PostureFrameIssue.nearHipMissing:
          picture += n;
      }
    }
    return PostureCaptureRetake(
      picture > sideOn
          ? PostureRetakeReason.notInPicture
          : PostureRetakeReason.notSideOn,
    );
  }
}
