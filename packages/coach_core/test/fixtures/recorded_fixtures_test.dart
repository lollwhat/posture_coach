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

      // Sanity checks that the take could hold the whole script with the
      // person in frame; not PP-2 thresholds, and not evidence that every
      // scripted rep was done (that comes from the rep traces). The developer's reps take
      // 1 to 2 s, so 30 s per take (first planned) was dropped for at least
      // 1 s per scripted rep on 26 Oct 2026.
      test('is long enough for the script, with poses in most frames', () {
        expect(
          f.duration,
          greaterThanOrEqualTo(
            Duration(seconds: f.labels.script.expectedRepCount),
          ),
        );
        expect(f.framesWithPose / f.frames.length, greaterThan(0.5));
      });

      // Passes trivially for fixtures recorded without a helper (no markers).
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
