// Offline evaluation of recorded takes: form-cue thresholds and agreement
// (O3, D26), angle accuracy (O1) and frame rate (O2). Prints Markdown that
// can be pasted into docs/.
//
// Split squat figures: since M14 (7 Dec 2026) CoachingSession repairs ML Kit
// leg label swaps in split stances, so every split squat run here is
// repaired. The 28 Nov O3 figures (docs/evaluation/o3-split-squat.md) came
// from the unrepaired code: check out the tag split-squat-pre-repair to
// reproduce them. The repaired figures are in
// docs/evaluation/o3-split-squat-swap-repair.md.
//
// Run from packages/coach_core. Fixture arguments may be files or
// directories (every *.json inside, except *.relabel.json sidecars).
//
//   dart run tool/evaluate.dart tune --exercise <exercise.json> --rule <id>
//       [--fault <label>] [--min-duration-ms <ms>] [--near-side left|right]
//       [--any-take] <fixtures...>
//     Chooses a threshold from TUNING takes only. Refuses held-out takes.
//
//   dart run tool/evaluate.dart evaluate --exercise <exercise.json>
//       --rule <id> [--fault ...] [--near-side ...] [--any-take]
//       <fixtures...>
//     Reports catch rate, false-cue rate and kappa on HELD-OUT takes only.
//     Refuses tuning takes. The threshold and minimum duration are read
//     from the exercise JSON (write tune's result there first), never from
//     the command line.
//
//   dart run tool/evaluate.dart holds --exercise <exercise.json>
//       [--near-side ...] [--max-range <deg>] [--min-hold-ms <ms>]
//       <fixtures...>
//     Lists still periods and the app's median driver angle in each (O1).
//
//   dart run tool/evaluate.dart angles --exercise <exercise.json>
//       --reference <a,b,c,...> [--use-holds <1,2,...>] [hold options]
//       <fixtures...>
//     Compares hold medians with hand-measured angles, in order (O1).
//
//   dart run tool/evaluate.dart fps <fixtures...>
//     Frame rate per take and overall (O2).
//
//   dart run tool/evaluate.dart timing <timing logs...>
//     Summarises O2 timing logs saved by a debug or recording build
//     (Documents/timing/timing_*.json): speech delay median, P90 and max,
//     camera start times, and fps per 10 s with min and median (NF-1,
//     NF-2). See docs/evaluation/o2-timing.md.
//
// A take's set comes from its notes ("tuning" or "held-out", D26). With
// --any-take, takes with neither word are accepted for a dry run and the
// output says it is not a D26 result; a take in the wrong set is still
// refused.
//
// Labels: each rep takes its fault from the take's script. To correct a rep
// that went wrong, put <fixture>.relabel.json next to the fixture:
//   {"reason": "lost count", "exclude": [7], "relabel": {"9": null}}
import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';

void main(List<String> args) {
  if (args.isEmpty) return _usage();
  final command = args.first;
  final Options o;
  try {
    o = Options.parse(args.skip(1).toList());
    switch (command) {
      case 'tune':
        _cue(o, TakeSet.tuning);
      case 'evaluate':
        _cue(o, TakeSet.heldOut);
      case 'holds':
        _holds(o);
      case 'angles':
        _angles(o);
      case 'fps':
        _fps(o);
      case 'timing':
        _timing(o);
      default:
        _usage();
    }
  } on UsageError catch (e) {
    stderr.writeln('evaluate: ${e.message}');
    exitCode = 64;
  }
}

void _usage() {
  stderr.writeln(
    'Usage: dart run tool/evaluate.dart '
    '<tune|evaluate|holds|angles|fps|timing> [options] <files...>\n'
    'See the comment at the top of tool/evaluate.dart.',
  );
  exitCode = 64;
}

final class UsageError implements Exception {
  UsageError(this.message);
  final String message;
}

final class Options {
  Options(this.values, this.flags, this.paths);

  static const _valued = {
    'exercise',
    'rule',
    'fault',
    'threshold',
    'min-duration-ms',
    'near-side',
    'reference',
    'use-holds',
    'max-range',
    'min-hold-ms',
  };
  static const _flags = {'any-take'};

  factory Options.parse(List<String> args) {
    final values = <String, String>{};
    final flags = <String>{};
    final paths = <String>[];
    for (var i = 0; i < args.length; i++) {
      final a = args[i];
      if (!a.startsWith('--')) {
        paths.add(a);
        continue;
      }
      final name = a.substring(2);
      if (_flags.contains(name)) {
        flags.add(name);
      } else if (_valued.contains(name)) {
        if (i + 1 >= args.length) throw UsageError('--$name needs a value');
        values[name] = args[++i];
      } else {
        throw UsageError('unknown option --$name');
      }
    }
    return Options(values, flags, paths);
  }

  final Map<String, String> values;
  final Set<String> flags;
  final List<String> paths;

  String require(String name) =>
      values[name] ?? (throw UsageError('--$name is required'));

  double? number(String name) => switch (values[name]) {
    null => null,
    final s =>
      double.tryParse(s) ?? (throw UsageError('--$name must be a number')),
  };

  List<double> numbers(String name) => [
    for (final s in require(name).split(','))
      double.tryParse(s.trim()) ??
          (throw UsageError('--$name: "$s" is not a number')),
  ];

  /// Fixture files in a stable order.
  List<File> fixtureFiles() {
    if (paths.isEmpty) throw UsageError('no fixtures given');
    final files = <File>[];
    for (final p in paths) {
      if (FileSystemEntity.isDirectorySync(p)) {
        files.addAll(
          Directory(p)
              .listSync()
              .whereType<File>()
              .where(
                (f) =>
                    f.path.endsWith('.json') &&
                    !f.path.endsWith('.relabel.json'),
              )
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path)),
        );
      } else {
        files.add(File(p));
      }
    }
    if (files.isEmpty) throw UsageError('no fixture files found');
    return files;
  }

  ExerciseDefinition exercise() => ExerciseDefinition.fromJson(
    jsonDecode(File(require('exercise')).readAsStringSync())
        as Map<String, Object?>,
  );

  Side? nearSide() => switch (values['near-side']) {
    null => null,
    final s => Side.fromName(s),
  };
}

String _name(File f) => f.uri.pathSegments.last;

String _n(double? v, [int digits = 2]) => v?.toStringAsFixed(digits) ?? '-';

void _cue(Options o, TakeSet wanted) {
  final exercise = o.exercise();
  final ruleId = o.require('rule');
  final rule = exercise.rules.firstWhere(
    (r) => r.id == ruleId,
    orElse: () => throw UsageError('${exercise.id} has no rule "$ruleId"'),
  );
  if (rule.status == ThresholdStatus.notMeasurableInView) {
    throw UsageError(
      '${rule.id} is marked not measurable in this view; it cannot be tuned',
    );
  }
  final fault = o.values['fault'] ?? faultForRule(rule.id);
  final Duration? minDuration;
  final double? threshold;
  if (wanted == TakeSet.heldOut) {
    // The threshold under test is the one written into the exercise data,
    // never a command-line value, so held-out takes cannot be used to try
    // thresholds (D26) and the setting evaluated is the one that ships.
    for (final flag in ['threshold', 'min-duration-ms']) {
      if (o.values.containsKey(flag)) {
        throw UsageError(
          '`evaluate` reads --$flag from the exercise JSON; write the value '
          'chosen by `tune` there (with its source) and drop the option',
        );
      }
    }
    threshold =
        rule.threshold ??
        (throw UsageError(
          '${rule.id} has no threshold in ${o.require('exercise')}; run '
          '`tune` and write the chosen value there first',
        ));
    minDuration = rule.minDuration;
  } else {
    threshold = null;
    final minMs = o.number('min-duration-ms');
    minDuration = minMs == null
        ? rule.minDuration
        : Duration(microseconds: (minMs * 1000).round());
  }
  if (rule.evaluation == RuleEvaluation.frame && minDuration == null) {
    throw UsageError(
      '${rule.id} is a frame rule: give --min-duration-ms (or set '
      'minDurationMs in the exercise JSON), fixed before looking at the '
      'takes',
    );
  }
  final anyTake = o.flags.contains('any-take');

  final takes = <TakeObservation>[];
  final relabels = <(String, List<String?>, RepRelabel)>[];
  final scriptFaults = <String>{};
  var dryRun = false;
  for (final file in o.fixtureFiles()) {
    final fixture = PoseFixture.decode(file.readAsStringSync());
    final set = TakeSet.fromNotes(fixture.header.notes);
    if (set != wanted && !(set == null && anyTake)) {
      throw UsageError(
        '${_name(file)} is ${set?.label ?? 'in no set'}; '
        '`${wanted == TakeSet.tuning ? 'tune' : 'evaluate'}` reads '
        '${wanted.label} takes only (D26)',
      );
    }
    if (set == null) dryRun = true;
    final faults = fixture.labels.script.repFaults;
    scriptFaults.addAll(faults.whereType<String>());
    final sidecar = File(
      file.path.replaceFirst(RegExp(r'\.json$'), '.relabel.json'),
    );
    final relabel = sidecar.existsSync()
        ? RepRelabel.fromJson(
            jsonDecode(sidecar.readAsStringSync()) as Map<String, Object?>,
          )
        : null;
    if (relabel != null) {
      for (final label in relabel.relabel.values.whereType<String>()) {
        if (!faults.contains(label)) {
          throw UsageError(
            '${_name(sidecar)}: "$label" is not a fault in this take\'s '
            'script (${faults.whereType<String>().toSet().join(', ')})',
          );
        }
      }
      relabels.add((_name(file), faults, relabel));
    }
    takes.add(
      observeTake(
        name: _name(file),
        exercise: exercise,
        rule: rule,
        fixture: fixture,
        nearSide: o.nearSide(),
        minDuration: minDuration,
        relabel: relabel,
      ),
    );
  }
  if (!scriptFaults.contains(fault)) {
    throw UsageError(
      'no take\'s script has the fault "$fault" (scripts have: '
      '${scriptFaults.join(', ')}); check --fault',
    );
  }

  final out = StringBuffer()
    ..writeln(
      '## ${wanted == TakeSet.tuning ? 'Tuning' : 'Held-out evaluation'}: '
      '`${rule.id}` on ${exercise.id}',
    )
    ..writeln();
  if (dryRun) {
    out
      ..writeln(
        '> **Dry run, not a D26 result:** some takes are marked neither '
        'tuning nor held-out.',
      )
      ..writeln();
  }
  out
    ..writeln(
      'Target fault `$fault`; rule fires when the rep statistic is '
      '${rule.comparison.name} the threshold'
      '${minDuration == null ? '' : ' (held for ${minDuration.inMilliseconds} ms)'}.',
    )
    ..writeln()
    ..writeln('| Take | Set | Reps counted / scripted | Used | Excluded |')
    ..writeln('| --- | --- | --- | --- | --- |');
  for (final t in takes) {
    out.writeln(
      '| ${t.name} | ${t.set?.label ?? '-'} | ${t.countedReps} / '
      '${t.expectedReps} | ${t.aligned ? 'yes' : '**no: count differs**'} | '
      '${t.excludedReps} |',
    );
  }
  final unaligned = takes.where((t) => !t.aligned).length;
  if (unaligned > 0) {
    out
      ..writeln()
      ..writeln(
        '$unaligned take(s) left out: the app counted a different number of '
        'reps from the script, so reps cannot be matched by position. '
        'Report this as a rep-counting result.',
      );
  }
  if (relabels.isNotEmpty) {
    out
      ..writeln()
      ..writeln('Label corrections (from `.relabel.json` sidecars):')
      ..writeln();
    for (final (name, faults, r) in relabels) {
      String label(String? f) => f ?? 'ordinary';
      for (final n in r.exclude.toList()..sort()) {
        out.writeln(
          '- $name rep $n (${label(faults[n - 1])}): excluded. ${r.reason}',
        );
      }
      for (final n in r.relabel.keys.toList()..sort()) {
        out.writeln(
          '- $name rep $n: ${label(faults[n - 1])} → '
          '${label(r.relabel[n])}. ${r.reason}',
        );
      }
    }
  }
  final reps = [for (final t in takes) ...t.reps];
  out
    ..writeln()
    ..writeln('Rep statistics (rep: label = value):')
    ..writeln();
  for (final t in takes.where((t) => t.aligned)) {
    out.writeln(
      '- ${t.name}: ${[for (final r in t.reps) '${r.number}: ${r.fault ?? 'ok'} = ${_n(r.statistic, 3)}'].join('; ')}',
    );
  }
  out.writeln();

  if (wanted == TakeSet.tuning) {
    final result = tuneThreshold(
      reps,
      targetFault: fault,
      comparison: rule.comparison,
    );
    out
      ..writeln(
        '| Threshold | Catch | False cue (ordinary) | Other fault | J |',
      )
      ..writeln('| --- | --- | --- | --- | --- |');
    for (final t in result.trials) {
      final a = t.agreement;
      final mark = identical(t, result.chosen) ? ' **chosen**' : '';
      out.writeln(
        '| ${_n(t.threshold, 3)}$mark | ${a.catchRate} | ${a.falseCueRate} | '
        '${a.otherFaultRate} | ${_n(a.youden)} |',
      );
    }
    out
      ..writeln()
      ..writeln(
        '**Chosen threshold: ${_n(result.chosen.threshold, 3)}** '
        '(highest J, then fewest flagged negative reps). Tuning figures are optimistic by construction; report '
        'only the held-out figures as the result.',
      );
    if (result.chosen.agreement.youden! <= 0) {
      out
        ..writeln()
        ..writeln(
          '> **Warning:** the best J is ${_n(result.chosen.agreement.youden)}: '
          'no threshold separates these reps better than chance. Check the '
          'rule\'s comparison direction and the labels before using it.',
        );
    }
  } else {
    final a = CueAgreement.of(
      reps,
      targetFault: fault,
      comparison: rule.comparison,
      threshold: threshold!,
    );
    out
      ..writeln(
        'Threshold ${_n(threshold, 3)}'
        '${minDuration == null ? '' : ', held ${minDuration.inMilliseconds} ms'}'
        ', read from ${o.require('exercise')}.',
      )
      ..writeln()
      ..writeln('| Measure | Result |')
      ..writeln('| --- | --- |')
      ..writeln('| Labelled deviations caught (D26 a) | ${a.catchRate} |')
      ..writeln('| Cues on ordinary reps (D26 b) | ${a.falseCueRate} |')
      ..writeln('| Cues on reps with a different fault | ${a.otherFaultRate} |')
      ..writeln('| Cohen\'s kappa, all reps (O3) | ${a.kappa} |')
      ..writeln()
      ..writeln(
        'Kappa compares "flagged" with "has `$fault`" over every rep; '
        'ordinary reps and reps with a different fault both count as "no". '
        'Single person (developer), developer\'s own labels (D21). The kappa '
        'interval is the large-sample approximation and is rough at this n'
        '${a.kappa.observed == 1 ? '; with perfect agreement its width is 0 '
                  'and not meaningful' : ''}.',
      );
  }
  stdout.write(out);
}

List<Hold> _holdsFor(Options o, ExerciseDefinition exercise, File file) {
  final fixture = PoseFixture.decode(file.readAsStringSync());
  final session = CoachingSession(
    exercise: exercise,
    nearSide: o.nearSide() ?? exercise.setup.nearSide,
  );
  final series = [
    for (final f in fixture.frames)
      () {
        final r = session.addFrame(f);
        return (r.timestamp, r.driver);
      }(),
  ];
  return detectHolds(
    series,
    maxRange: o.number('max-range') ?? 4,
    minDuration: Duration(
      milliseconds: (o.number('min-hold-ms') ?? 2000).round(),
    ),
  );
}

List<(String, Hold)> _allHolds(Options o, ExerciseDefinition exercise) => [
  for (final f in o.fixtureFiles())
    for (final h in _holdsFor(o, exercise, f)) (_name(f), h),
];

String _s(Duration d) => (d.inMilliseconds / 1000).toStringAsFixed(1);

void _holds(Options o) {
  final exercise = o.exercise();
  final holds = _allHolds(o, exercise);
  final out = StringBuffer()
    ..writeln('## Holds: ${exercise.id} driver')
    ..writeln()
    ..writeln('| # | Take | From (s) | To (s) | Frames | Median | Range |')
    ..writeln('| --- | --- | --- | --- | --- | --- | --- |');
  for (final (i, (name, h)) in holds.indexed) {
    out.writeln(
      '| ${i + 1} | $name | ${_s(h.start)} | ${_s(h.end)} | ${h.frames} | '
      '${_n(h.median, 1)} | ${_n(h.min, 1)}–${_n(h.max, 1)} |',
    );
  }
  out
    ..writeln()
    ..writeln(
      'Match these to the photos by time and order. Pass the matching hold '
      'numbers to `angles --use-holds` if there are extra holds (e.g. '
      'standing before the first pose).',
    );
  stdout.write(out);
}

void _angles(Options o) {
  final exercise = o.exercise();
  final reference = o.numbers('reference');
  final holds = _allHolds(o, exercise);
  final chosen = o.values.containsKey('use-holds')
      ? [
          for (final v in o.numbers('use-holds'))
            if (v != v.roundToDouble() || v < 1 || v > holds.length)
              throw UsageError('--use-holds: no hold ${v.toString()}')
            else
              holds[v.toInt() - 1],
        ]
      : holds;
  if (chosen.length != reference.length) {
    throw UsageError(
      '${chosen.length} holds but ${reference.length} reference angles; '
      'run `holds` and pick the matching ones with --use-holds',
    );
  }
  final a = AngleAgreement([for (final (_, h) in chosen) h.median], reference);
  final loa = a.limitsOfAgreement;
  final out = StringBuffer()
    ..writeln('## O1 angle accuracy: ${exercise.id} driver')
    ..writeln()
    ..writeln('| Pose | Take | Hold (s) | App | Reference | App − reference |')
    ..writeln('| --- | --- | --- | --- | --- | --- |');
  for (final (i, (name, h)) in chosen.indexed) {
    out.writeln(
      '| ${i + 1} | $name | ${_s(h.start)}–${_s(h.end)} | ${_n(h.median, 1)} | '
      '${_n(reference[i], 1)} | ${_n(a.differences[i], 1)} |',
    );
  }
  out
    ..writeln()
    ..writeln('| Measure | Result |')
    ..writeln('| --- | --- |')
    ..writeln('| Poses | ${a.n} |')
    ..writeln(
      '| Mean absolute error | ${_n(a.meanAbsoluteError, 1)}° '
      '(target ≤ 10°, provisional: '
      '${a.meanAbsoluteError <= 10 ? 'met' : 'not met'}) |',
    )
    ..writeln('| Largest error | ${_n(a.maxAbsoluteError, 1)}° |')
    ..writeln('| Bias (app − reference) | ${_n(a.bias, 1)}° |')
    ..writeln(
      '| 95% limits of agreement | '
      '${loa == null ? '-' : '${_n(loa.$1, 1)}° to ${_n(loa.$2, 1)}°'} |',
    );
  stdout.write(out);
}

void _fps(Options o) {
  final out = StringBuffer()
    ..writeln('## O2 frame rate (processed frames, from fixture timestamps)')
    ..writeln()
    ..writeln(
      '| Take | Duration (s) | Frames | Mean fps | Lowest second | '
      '10th pct second | Longest gap (ms) | With pose |',
    )
    ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- |');
  var frames = 0;
  var seconds = 0.0;
  int? lowest;
  for (final file in o.fixtureFiles()) {
    final fixture = PoseFixture.decode(file.readAsStringSync());
    final r = TakeFrameRate.of(fixture);
    final d = r.summary.duration.inMicroseconds / 1e6;
    frames += r.frames;
    seconds += d;
    if (r.lowestSecond case final l?) {
      lowest = lowest == null || l < lowest ? l : lowest;
    }
    out.writeln(
      '| ${_name(file)} | ${_n(d, 1)} | ${r.frames} | ${_n(r.meanFps, 1)} | '
      '${r.lowestSecond ?? '-'} | ${r.p10Second ?? '-'} | '
      '${r.longestGap.inMilliseconds} | ${(r.poseShare * 100).round()}% |',
    );
  }
  out
    ..writeln()
    ..writeln(
      'Overall: ${_n(seconds > 0 ? frames / seconds : null, 1)} fps mean, '
      'lowest second ${lowest ?? '-'} (target ≥ 20 fps, provisional). '
      'Frames dropped while the detector was busy are not in the files, and '
      'cue latency (NF-2) cannot be measured from fixtures.',
    );
  stdout.write(out);
}

void _timing(Options o) {
  final logs = <TimingLog>[];
  for (final file in o.fixtureFiles()) {
    try {
      logs.add(
        TimingLog.fromJson(
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
          source: _name(file),
        ),
      );
    } on FormatException catch (e) {
      throw UsageError('${file.path}: ${e.message}');
    } on TypeError {
      throw UsageError('${file.path}: not a valid timing log');
    }
  }
  stdout.write(TimingSummary(logs).toMarkdown());
}
