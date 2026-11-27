import '../fixtures/pose_fixture.dart';
import '../pose/joint.dart';
import '../pose/pose_stream_stats.dart';

/// Frame rate of one recorded take, from its frame timestamps (O2, NF-1).
///
/// A fixture holds only the frames the detector processed, so this is the
/// processed rate; frames dropped while the detector was busy are not in
/// the file. Cue latency (NF-2) cannot be read from a fixture.
final class TakeFrameRate {
  TakeFrameRate._(this.summary, this.longestGap, this.frames);

  factory TakeFrameRate.of(PoseFixture fixture) {
    final stats = PoseStreamStats(trackedJoints: Joint.values);
    var longest = Duration.zero;
    Duration? previous;
    for (final f in fixture.frames) {
      stats
        ..recordDelivered(f.timestamp)
        ..recordProcessed(
          at: f.timestamp,
          latency: Duration.zero,
          frame: f.landmarks.isEmpty ? null : f,
        );
      if (previous != null && f.timestamp - previous > longest) {
        longest = f.timestamp - previous;
      }
      previous = f.timestamp;
    }
    return TakeFrameRate._(stats.summary(), longest, fixture.frames.length);
  }

  final PoseStreamSummary summary;

  /// Longest time between two consecutive processed frames.
  final Duration longestGap;
  final int frames;

  double? get meanFps => summary.meanFps;

  /// Fewest frames in any whole second.
  int? get lowestSecond => summary.minWindowFps;

  /// 10th-percentile whole-second count.
  int? get p10Second => summary.p10WindowFps;

  double get poseShare =>
      frames == 0 ? 0 : summary.framesWithPose / summary.processedFrames;
}
