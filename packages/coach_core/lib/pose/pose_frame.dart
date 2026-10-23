import 'joint.dart';
import 'landmark.dart';

/// One frame of pose output from the detector, in `coach_core` terms.
///
/// Produced by the platform adapter from an ML Kit pose; ML Kit types never
/// appear here. All landmarks are in image pixel coordinates of the upright
/// image ([imageWidth] x [imageHeight]) and keyed by the user's
/// **anatomical** side. Front-camera mirroring has already been handled by
/// the adapter.
///
/// This is also the unit of recorded fixtures (a JSON list of frames). Frames
/// hold landmark data only, never image pixels (NF-4).
final class PoseFrame {
  PoseFrame({
    required this.timestamp,
    required this.imageWidth,
    required this.imageHeight,
    required Map<Joint, Landmark> landmarks,
  }) : landmarks = Map.unmodifiable(landmarks);

  /// Throws [FormatException] if [json] is malformed or names an unknown
  /// joint.
  factory PoseFrame.fromJson(Map<String, Object?> json) {
    int readInt(String key) => switch (json[key]) {
      final int v => v,
      _ => throw FormatException('PoseFrame: "$key" must be an int', json),
    };
    final rawLandmarks = switch (json['landmarks']) {
      final Map<String, Object?> m => m,
      _ => throw FormatException('PoseFrame: "landmarks" must be a map', json),
    };
    return PoseFrame(
      timestamp: Duration(microseconds: readInt('timestampUs')),
      imageWidth: readInt('imageWidth'),
      imageHeight: readInt('imageHeight'),
      landmarks: {
        for (final MapEntry(:key, :value) in rawLandmarks.entries)
          _jointByName(key): switch (value) {
            final Map<String, Object?> m => Landmark.fromJson(m),
            _ => throw FormatException(
              'PoseFrame: landmark "$key" must be a map',
              json,
            ),
          },
      },
    );
  }

  /// Default minimum [Landmark.likelihood] for [landmark] to treat a landmark
  /// as measurable.
  // TODO(threshold): source needed. Placeholder until the Increment 1 pose
  // spike measures likelihood distributions on device.
  static const double defaultMinLikelihood = 0.5;

  /// Monotonic time of the camera frame, relative to an arbitrary origin
  /// (e.g. stream start). Use differences between frames, not absolute values.
  final Duration timestamp;

  /// Width in pixels of the upright image the landmarks are expressed in.
  final int imageWidth;

  /// Height in pixels of the upright image the landmarks are expressed in.
  final int imageHeight;

  /// All landmarks the detector returned, including low-likelihood ones.
  /// Unmodifiable. Prefer [landmark] for measurement.
  final Map<Joint, Landmark> landmarks;

  /// The landmark for [joint], or `null` if it is missing, its likelihood is
  /// below [minLikelihood], or any of its likelihood, x or y is NaN or
  /// infinite. Callers treat `null` as "not measurable this frame", so code
  /// downstream of this lookup can assume finite values.
  Landmark? landmark(
    Joint joint, {
    double minLikelihood = defaultMinLikelihood,
  }) {
    final l = landmarks[joint];
    // Written positively so a NaN likelihood fails the check.
    if (l == null ||
        !(l.likelihood >= minLikelihood) ||
        !l.x.isFinite ||
        !l.y.isFinite) {
      return null;
    }
    return l;
  }

  Map<String, Object?> toJson() => {
    'timestampUs': timestamp.inMicroseconds,
    'imageWidth': imageWidth,
    'imageHeight': imageHeight,
    'landmarks': {
      for (final MapEntry(:key, :value) in landmarks.entries)
        key.name: value.toJson(),
    },
  };

  @override
  bool operator ==(Object other) {
    if (other is! PoseFrame ||
        other.timestamp != timestamp ||
        other.imageWidth != imageWidth ||
        other.imageHeight != imageHeight ||
        other.landmarks.length != landmarks.length) {
      return false;
    }
    for (final MapEntry(:key, :value) in landmarks.entries) {
      if (other.landmarks[key] != value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    timestamp,
    imageWidth,
    imageHeight,
    Object.hashAllUnordered(
      landmarks.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );

  @override
  String toString() =>
      'PoseFrame(timestamp: $timestamp, image: ${imageWidth}x$imageHeight, '
      'landmarks: ${landmarks.length})';
}

final _jointsByName = Joint.values.asNameMap();

Joint _jointByName(String name) =>
    _jointsByName[name] ?? (throw FormatException('Unknown joint "$name"'));
