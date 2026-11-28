import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';

/// Regression tests for the six wall slide takes of 28 Nov 2026
/// (wall_slide_front_v1, iPhone 16 Plus, front camera, developer), recorded
/// in the script's start position (upper arms at shoulder height, forearms up
/// the wall). Rep levels and the uneven-elbow threshold were tuned on takes
/// 1, 3 and 5 only; 2, 4 and 6 are held out (D26,
/// docs/evaluation/o3-wall-slide.md).
///
/// `reps` is the hand count: wrist-height cycles counted in the driver trace
/// (tool/rep_trace.dart --frames) and confirmed by the developer (11 each:
/// 5 good, 3 uneven elbows, 3 half range). `flagged` is the uneven-elbow
/// result per rep, as reported in the O3 document; it locks those figures to
/// the shipped data, so a change to the levels, the rule or the smoother
/// that moves them fails here.
const _takes = {
  '20261128T085543Z': (
    take: 1,
    set: TakeSet.tuning,
    reps: 11,
    flagged: [7, 8, 9],
  ),
  '20261128T085619Z': (
    take: 2,
    set: TakeSet.heldOut,
    reps: 11,
    flagged: [6, 7, 8, 9, 10],
  ),
  '20261128T085648Z': (
    take: 3,
    set: TakeSet.tuning,
    reps: 11,
    flagged: [6, 7, 8, 9],
  ),
  '20261128T085744Z': (
    take: 4,
    set: TakeSet.heldOut,
    reps: 11,
    flagged: [6, 7, 8, 9, 11],
  ),
  '20261128T085812Z': (
    take: 5,
    set: TakeSet.tuning,
    reps: 11,
    flagged: [6, 7, 8, 9],
  ),
  '20261128T085843Z': (
    take: 6,
    set: TakeSet.heldOut,
    reps: 11,
    flagged: [7, 8, 9],
  ),
};

void main() {
  late ExerciseDefinition wallSlide;
  setUpAll(
    () async => wallSlide = (await loadShipped()).exercises['wall_slide']!,
  );

  test('all six takes are committed', () {
    final names = Directory('test/fixtures/recorded')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where(
          (n) => n.startsWith('wall_slide_front_v1_front_developer_202611'),
        )
        .toSet();
    expect(names, {
      for (final k in _takes.keys)
        'wall_slide_front_v1_front_developer_$k.json',
    });
  });

  for (final MapEntry(key: stamp, value: t) in _takes.entries) {
    group('take ${t.take} ($stamp)', () {
      late PoseFixture fixture;
      setUpAll(
        () => fixture = PoseFixture.decode(
          File(
            'test/fixtures/recorded/wall_slide_front_v1_front_developer_$stamp.json',
          ).readAsStringSync(),
        ),
      );

      test('notes give the take, its set and the start position', () {
        final notes = fixture.header.notes;
        expect(notes, startsWith('Take ${t.take} of 6, '));
        expect(TakeSet.fromNotes(notes), t.set);
        expect(notes, contains('forearms up the wall'));
        expect(notes, contains("developer's confirmation"));
      });

      test('counts the hand-counted ${t.reps} reps (FC-6)', () {
        final s = CoachingSession(exercise: wallSlide);
        fixture.frames.forEach(s.addFrame);
        expect(s.repCount, t.reps);
        expect(s.repCount, fixture.labels.script.expectedRepCount);
      });

      test('uneven-elbow cue flags reps ${t.flagged.join(', ')} (O3)', () {
        final s = CoachingSession(exercise: wallSlide);
        final flagged = <int>[];
        for (final f in fixture.frames) {
          final rep = s.addFrame(f).completedRep;
          if (rep != null && rep.flaggedRules.contains('uneven_elbow_height')) {
            flagged.add(rep.number);
          }
        }
        expect(flagged, t.flagged);
      });
    });
  }
}
