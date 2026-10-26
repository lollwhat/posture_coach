/// A single detected body landmark in one frame.
///
/// Coordinate conventions:
/// - [x] and [y] are in **image pixel coordinates** of the upright
///   (rotation-corrected) image: origin top-left, x to the right, y down.
///   They are never normalised, so angles computed from them are not
///   distorted by the image aspect ratio.
/// - [z] is the detector's relative depth estimate. It is stored for later
///   analysis but not used: angles are 2D (camera plane) for now.
/// - [likelihood] is the detector's in-frame likelihood in `[0, 1]`.
///
/// Mirroring is the platform adapter's job; a [Landmark] is already in the
/// user's anatomical frame of reference by the time it reaches `coach_core`.
final class Landmark {
  const Landmark({
    required this.x,
    required this.y,
    this.z = 0,
    required this.likelihood,
  });

  /// Throws [FormatException] if [json] is malformed.
  factory Landmark.fromJson(Map<String, Object?> json) {
    double read(String key) => switch (json[key]) {
      final num v => v.toDouble(),
      _ => throw FormatException('Landmark: "$key" must be a number', json),
    };
    return Landmark(
      x: read('x'),
      y: read('y'),
      z: json.containsKey('z') ? read('z') : 0,
      likelihood: read('likelihood'),
    );
  }

  /// Horizontal position in image pixels (upright orientation).
  final double x;

  /// Vertical position in image pixels (upright orientation), increasing down.
  final double y;

  /// Relative depth from the detector. Stored, not used.
  final double z;

  /// Detector likelihood that the landmark is present and in frame, `[0, 1]`.
  final double likelihood;

  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    'z': z,
    'likelihood': likelihood,
  };

  @override
  bool operator ==(Object other) =>
      other is Landmark &&
      other.x == x &&
      other.y == y &&
      other.z == z &&
      other.likelihood == likelihood;

  @override
  int get hashCode => Object.hash(x, y, z, likelihood);

  @override
  String toString() => 'Landmark(x: $x, y: $y, z: $z, likelihood: $likelihood)';
}
