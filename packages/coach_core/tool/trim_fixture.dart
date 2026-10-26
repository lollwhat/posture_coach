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
  final trimmed = f.trimmedAt(
    Duration(milliseconds: int.parse(args[2])),
    reason: args[3],
  );
  File(args[1]).writeAsStringSync(trimmed.encode());
  stdout.writeln(
    '${args[1]}: ${trimmed.frames.length} of ${f.frames.length} frames kept',
  );
}
