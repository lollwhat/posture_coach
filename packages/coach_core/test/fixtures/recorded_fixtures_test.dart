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

      // Sanity checks that the take holds a whole script with the person in
      // frame; not PP-2 thresholds. 11 reps at the developer's pace take
      // about 20 s, so 20 s (not the 30 s first planned) was accepted on
      // 26 Oct 2026.
      test('is at least 20 s long with poses in most frames', () {
        expect(f.duration, greaterThanOrEqualTo(const Duration(seconds: 20)));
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
