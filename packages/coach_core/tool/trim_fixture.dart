// Cuts a fixture's end, e.g. the developer walking to the phone after the
// last scripted rep, and records the cut in the header notes. Frames are
// otherwise unchanged (still raw).
//
// Usage: dart run tool/trim_fixture.dart <in.json> <out.json> <end-ms> <reason>
import 'dart:io';

import 'package:coach_core/coach_core.dart';

void main(List<String> args) {
  if (args.length != 4 || int.tryParse(args[2]) == null) {
    stderr.writeln(
      'Usage: dart run tool/trim_fixture.dart <in.json> <out.json> <end-ms> '
      '<reason>',
    );
    exitCode = 64;
    return;
  }
  final f = PoseFixture.decode(File(args[0]).readAsStringSync());
  final end = Duration(milliseconds: int.parse(args[2]));
  final h = f.header;
  final note =
      'Trimmed after ${(end.inMilliseconds / 1000).toStringAsFixed(2)} s '
      '(was ${(f.duration.inMilliseconds / 1000).toStringAsFixed(2)} s): '
      '${args[3]}';
  final trimmed = PoseFixture(
    header: FixtureHeader(
      exercise: h.exercise,
      cameraView: h.cameraView,
      camera: h.camera,
      device: h.device,
      os: h.os,
      recordedAt: h.recordedAt,
      subject: h.subject,
      imageWidth: h.imageWidth,
      imageHeight: h.imageHeight,
      notes: [h.notes, note].where((n) => n.isNotEmpty).join(' '),
    ),
    labels: FixtureLabels(
      script: f.labels.script,
      markers: [...f.labels.markers.where((m) => m <= end)],
    ),
    frames: [...f.frames.where((fr) => fr.timestamp <= end)],
  );
  File(args[1]).writeAsStringSync(trimmed.encode());
  stdout.writeln(
    '${args[1]}: ${trimmed.frames.length} of ${f.frames.length} frames kept',
  );
}
