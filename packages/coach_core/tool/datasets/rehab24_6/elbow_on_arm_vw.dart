// The wall slide's `uneven_elbow_height` on REHAB24-6 Arm VW correct reps
// (sprint module D7 step 3, D50). Run locally against the data folder, never
// in CI: the dataset fixtures stay outside the repository (D50(f)).
//
// How it is measured is pre-registered in docs/evaluation/rehab24-6-plan.md
// (section 8, module D7 amendment): the rule as written in
// assets/exercises/wall_slide.json, on app-smoothed frames, inside each
// labelled correct rep's time window, tuning subjects only. Held-out
// subjects are E2's held-out data for the same measurement, so their files
// are skipped on the header, before any frame is turned into a pose frame or measured.
//
// Arm VW is a similar movement, not the wall slide.
//
// Usage (from packages/coach_core):
//   dart run tool/datasets/rehab24_6/elbow_on_arm_vw.dart \
//       ~/Desktop/fyp-external-data/rehab24-6/fixtures/mediapipe
import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln(
      'Usage: dart run tool/datasets/rehab24_6/elbow_on_arm_vw.dart '
      '<MediaPipe dataset fixtures dir>',
    );
    exitCode = 64;
    return;
  }
  try {
    stdout.write(_run(Directory(args[0])));
  } on FormatException catch (e) {
    stderr.writeln('elbow_on_arm_vw: ${e.message}');
    exitCode = 1;
  }
}

String _f(double? v, [int d = 2]) => v?.toStringAsFixed(d) ?? '–';

String _run(Directory dir) {
  final wallSlide = ExerciseDefinition.fromJson(
    jsonDecode(
          File('../../assets/exercises/wall_slide.json').readAsStringSync(),
        )
        as Map<String, Object?>,
  );
  final rule = wallSlide.rules.singleWhere(
    (r) => r.id == 'uneven_elbow_height',
  );
  final threshold = rule.threshold!;
  final minDuration = rule.minDuration!;
  final context = MeasureContext(view: CameraView.front);

  final files =
      dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  final out = StringBuffer()
    ..writeln(
      '## Wall slide `uneven_elbow_height` on Arm VW correct reps '
      '(tuning subjects)',
    )
    ..writeln()
    ..writeln(
      'Rule as written: above ${_f(threshold)} shoulder widths for '
      '${minDuration.inMilliseconds} ms, app-smoothed frames, inside each '
      'labelled correct rep. "Peak" is the highest value held for '
      '${minDuration.inMilliseconds} ms.',
    )
    ..writeln()
    ..writeln(
      '| Recording | Subject | Correct reps | Fired | Not measurable | '
      'Peak median | Peak range |',
    )
    ..writeln('| --- | --- | --- | --- | --- | --- | --- |');

  var skipped = 0;
  final all = <double?>[];
  final bySubject = <String, List<double?>>{};
  for (final file in files) {
    final source = file.readAsStringSync();
    final header = FixtureHeader.fromJson(
      (jsonDecode(source) as Map<String, Object?>)['header']!
          as Map<String, Object?>,
    );
    if (header.exercise != 'w_to_v_raise' || header.dataset == null) continue;
    if (header.dataset!.set != EvaluationSet.tuning) {
      skipped++;
      continue;
    }
    final fixture = PoseFixture.decode(source);
    // Checks the header against the pre-registered split as well.
    if (TakeSet.of(fixture) != TakeSet.tuning) {
      throw FormatException('${file.path}: not a tuning subject');
    }
    final peaks = sustainedPeaks(
      frames: smoothAsApp(fixture.frames),
      measurement: rule.measurement,
      context: context,
      windows: labelledRepWindows(fixture, correct: true),
      minDuration: minDuration,
    );
    if (peaks.isEmpty) continue;
    all.addAll(peaks);
    (bySubject[header.subject] ??= []).addAll(peaks);
    final v = peaks.whereType<double>().toList();
    out.writeln(
      '| ${header.dataset!.recordingId} | ${header.subject} | '
      '${peaks.length} | ${peaks.where((p) => firesAbove(p, threshold)).length}'
      ' | ${peaks.length - v.length} | ${_f(median(v))} | '
      '${v.isEmpty ? '–' : '${_f(v.reduce((a, b) => a < b ? a : b))}–'
                '${_f(v.reduce((a, b) => a > b ? a : b))}'} |',
    );
  }

  Proportion fired(List<double?> p) =>
      Proportion(p.where((x) => firesAbove(x, threshold)).length, p.length);

  out
    ..writeln()
    ..writeln('| Subject | Correct reps fired on (95% Wilson CI) |')
    ..writeln('| --- | --- |');
  for (final e
      in bySubject.entries.toList()..sort((a, b) => a.key.compareTo(b.key))) {
    out.writeln('| ${e.key} | ${fired(e.value)} |');
  }
  out
    ..writeln('| Pooled | ${fired(all)} |')
    ..writeln()
    ..writeln(
      'Held-out subjects\' recordings skipped on the header (E2 holds them '
      'out): $skipped. A rep with no ${minDuration.inMilliseconds} ms run of '
      'measurable frames counts as not fired.',
    );
  return out.toString();
}
