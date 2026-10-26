import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

/// Checks every committed device recording under `test/fixtures/recorded/`.
void main() {
  final files =
      Directory('test/fixtures/recorded')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    group(file.uri.pathSegments.last, () {
      late PoseFixture f;
      setUpAll(() => f = PoseFixture.decode(file.readAsStringSync()));

      test('is the developer, never a participant (D11, 8.1)', () {
        expect(f.header.subject, 'developer');
      });

      // A sanity check that the person was in frame, not a PP-2 threshold.
      test('is at least 30 s long with poses in most frames', () {
        expect(f.duration, greaterThanOrEqualTo(const Duration(seconds: 30)));
        expect(f.framesWithPose / f.frames.length, greaterThan(0.5));
      });

      test('markers fall inside the recording', () {
        // A tap just before stop can follow the last processed frame by up
        // to a frame interval plus detector time.
        const slack = Duration(milliseconds: 200);
        for (final m in f.labels.markers) {
          expect(m, lessThanOrEqualTo(f.duration + slack));
        }
      });
    });
  }
}
