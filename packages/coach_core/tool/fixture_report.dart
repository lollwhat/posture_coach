// Prints landmark visibility for recorded fixtures, in the same form as the
// pose spike reports (docs/spikes/increment-1-pose-spike.md).
//
// Usage: dart run tool/fixture_report.dart <fixture.json>...
import 'dart:io';

import 'package:coach_core/coach_core.dart';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln(
      'Usage: dart run tool/fixture_report.dart <fixture.json>...',
    );
    exitCode = 64;
    return;
  }
  for (final path in args) {
    final f = PoseFixture.decode(File(path).readAsStringSync());
    final h = f.header;
    final stats = PoseStreamStats(trackedJoints: Joint.values);
    for (final frame in f.frames) {
      stats
        ..recordDelivered(frame.timestamp)
        ..recordProcessed(
          at: frame.timestamp,
          latency: Duration.zero,
          frame: frame.landmarks.isEmpty ? null : frame,
        );
    }
    final s = stats.summary();
    String pct(double? v) => v == null ? '-' : '${(v * 100).round()}%';
    const levels = [0.5, 0.7, 0.8, 0.9];
    stdout
      ..writeln('=== ${File(path).uri.pathSegments.last} ===')
      ..writeln(
        '${h.exercise} ${h.cameraView.name} view, ${h.camera.name} camera, '
        '${h.imageWidth}x${h.imageHeight}, ${h.device}, ${h.os}',
      )
      ..writeln(
        'duration_s: ${(f.duration.inMilliseconds / 1000).toStringAsFixed(1)} '
        'frames: ${f.frames.length} with_pose: ${f.framesWithPose} '
        'fps: ${s.meanFps?.toStringAsFixed(1) ?? '-'} '
        'markers: ${f.labels.markers.length} '
        'expected_reps: ${f.labels.script.expectedRepCount}',
      )
      ..writeln('likelihood >= ${levels.join(' / ')} (share of all frames):');
    for (final joint in Joint.values) {
      stdout.writeln(
        '  ${joint.name}: '
        '${levels.map((l) => pct(s.fractionAtLeast(joint, l))).join(' / ')}',
      );
    }
    if (h.notes.isNotEmpty) stdout.writeln('notes: ${h.notes}');
    stdout.writeln();
  }
}
