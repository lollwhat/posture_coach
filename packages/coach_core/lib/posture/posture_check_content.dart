import '../coaching/json_read.dart';

/// The posture check's user-facing content (HE-5, D31; PP-1 style data,
/// RE-3): setup steps, a neutral line saying what the numbers are, and
/// whether the trend view is on.
final class PostureCheckContent {
  PostureCheckContent({
    required this.version,
    required List<String> setupSteps,
    required this.explanation,
    required this.trendEnabled,
    this.trendNoiseDegrees,
  }) : setupSteps = List.unmodifiable(setupSteps) {
    if (setupSteps.isEmpty) {
      throw ArgumentError.value(setupSteps, 'setupSteps', 'must not be empty');
    }
    // D31: a trend is shown only once the multi-day run (O6) passes, and
    // then always with the noise line, so it needs the measured MDC.
    if (trendEnabled &&
        (trendNoiseDegrees == null ||
            trendNoiseDegrees! <= 0 ||
            trendNoiseDegrees! > trendPassMarkDegrees)) {
      throw ArgumentError.value(
        trendNoiseDegrees,
        'trendNoiseDegrees',
        'the trend needs the O6 MDC95, at most the '
            '$trendPassMarkDegrees degree pass mark',
      );
    }
  }

  /// The O6 pass mark (D31, fixed 26 Nov before any data): the pooled
  /// craniovertebral-angle gain from exercise versus control, Xing et al.
  /// (2026), J Pain Res 19, doi:10.2147/JPR.S614524. An MDC above it is a
  /// partial result: snapshot only, no trend.
  static const trendPassMarkDegrees = 3.38;

  /// Placeholder in [setupSteps] for the side facing the phone ("left").
  static const sidePlaceholder = '{side}';

  final String version;

  /// Steps in order; [sidePlaceholder] is replaced with the chosen side.
  final List<String> setupSteps;

  /// One short neutral line on what the numbers are.
  final String explanation;

  /// Whether the trend view is shown. False until O6 passes (D31).
  final bool trendEnabled;

  /// MDC95 of the averaged check from O6, in degrees: head-angle changes
  /// smaller than this may be measurement noise. `null` until measured.
  final double? trendNoiseDegrees;

  /// The setup steps for [side] ("left" or "right").
  List<String> stepsFor(String side) => [
    for (final s in setupSteps) s.replaceAll(sidePlaceholder, side),
  ];

  /// Parses the `posture_check.json` asset. Throws [FormatException] if it
  /// is malformed, or turns the trend on without an O6 MDC.
  factory PostureCheckContent.parse(String source) {
    const type = 'PostureCheckContent';
    final json = decodeJsonMap(source, type);
    final trend = readMap(json, 'trend', type);
    final enabled = switch (trend['enabled']) {
      final bool b => b,
      _ => throw FormatException('$type: "trend.enabled" must be a bool'),
    };
    try {
      return PostureCheckContent(
        version: readString(json, 'version', type),
        setupSteps: [
          for (final s in readList(json, 'setupSteps', type))
            s is String
                ? s
                : throw FormatException('$type: setup steps must be strings'),
        ],
        explanation: readString(json, 'explanation', type),
        trendEnabled: enabled,
        trendNoiseDegrees: readOptionalDouble(trend, 'noiseDegrees', type),
      );
    } on ArgumentError catch (e) {
      throw FormatException('$type: ${e.name}: ${e.message}');
    }
  }
}
