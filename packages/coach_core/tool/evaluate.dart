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
//   dart run tool/evaluate.dart count --exercise <exercise.json>
//       --set tuning|held-out [--near-side ...] [--any-take] <fixtures...>
//     Rep counting per recording: the app's count against the labelled
//     (or scripted) count, and the share within ±1 rep (pre-registration
//     section 7). Refuses recordings of the other set.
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
// Dataset fixtures (REHAB24-6, D50; sprint module D5) carry labelled reps
// with times and correct/incorrect. Their reps are matched to the app's by
// time overlap, not by position (rules in lib/evaluation/rep_matching.dart):
// labelled reps with no app rep are missed, app reps with no labelled rep
// are extra unless they fall in an excluded rep's time, and a recording
// whose matching fails is listed and left out. For a cue, the incorrect
// reps are the positives (D50(d)), so the catch rate is a lower bound.
// `evaluate` reports the figures pooled and per subject.
//
// A take's set comes from its notes ("tuning" or "held-out", D26); a dataset
// fixture's from its header `set`, checked against the pre-registered
// subject split (docs/evaluation/rehab24-6-plan.md section 2). With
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
      case 'count':
        _count(o);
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
    '<tune|evaluate|count|holds|angles|fps|timing> [options] <files...>\n'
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
    'set',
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
  var datasetTakes = false;
  for (final file in o.fixtureFiles()) {
    final fixture = PoseFixture.decode(file.readAsStringSync());
    final TakeSet? set;
    try {
      set = TakeSet.forExercise(fixture, exercise.id);
    } on FormatException catch (e) {
      throw UsageError('${_name(file)}: ${e.message}');
    }
    if (fixture.header.dataset != null &&
        wanted == TakeSet.tuning &&
        existingCueExercises.contains(exercise.id)) {
      throw UsageError(
        '${exercise.id} was tuned on the developer\'s takes; every dataset '
        'subject is held out for it (rehab24-6-plan.md section 1), so '
        '`tune` does not read ${_name(file)}',
      );
    }
    if (set != wanted && !(set == null && anyTake)) {
      throw UsageError(
        '${_name(file)} is ${set?.label ?? 'in no set'}; '
        '`${wanted == TakeSet.tuning ? 'tune' : 'evaluate'}` reads '
        '${wanted.label} takes only (D26)',
      );
    }
    if (set == null) dryRun = true;
    final faults = fixture.labels.script.repFaults;
    if (fixture.header.dataset != null) {
      // Dataset fixture: its incorrect reps stand for the target fault.
      datasetTakes = true;
    } else {
      scriptFaults.addAll(faults.whereType<String>());
    }
    final sidecar = File(
      file.path.replaceFirst(RegExp(r'\.json$'), '.relabel.json'),
    );
    if (fixture.header.dataset != null && sidecar.existsSync()) {
      throw UsageError(
        '${_name(sidecar)}: relabel sidecars are not supported on dataset '
        'fixtures',
      );
    }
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
        targetFault: fault,
      ),
    );
  }
  if ((!datasetTakes || scriptFaults.isNotEmpty) &&
      !scriptFaults.contains(fault)) {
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
    ..writeln();
  if (datasetTakes) {
    out
      ..writeln(
        'Dataset fixtures: their labelled reps are matched to the app\'s '
        'reps by time overlap. Their **incorrect** reps are the positives and '
        'stand for `$fault` (D50(d)); their correct reps are ordinary. An '
        'incorrect rep may have a mistake other than this cue\'s, so the '
        'catch rate on them is a lower bound, and it covers matched reps only. '
        'Missed and extra reps are rep-counting results and are not in the '
        'cue figures.',
      )
      ..writeln();
  }
  writeTakeTable(out, takes);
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
      ..writeln(
        '| Labelled deviations caught (D26 a)'
        '${datasetTakes ? '; a lower bound on dataset reps' : ''} | '
        '${a.catchRate} |',
      )
      ..writeln('| Cues on ordinary reps (D26 b) | ${a.falseCueRate} |')
      ..writeln('| Cues on reps with a different fault | ${a.otherFaultRate} |')
      ..writeln('| Cohen\'s kappa, all reps (O3) | ${a.kappa} |');
    if (datasetTakes) {
      final extras = [for (final t in takes) ...t.extraStatistics];
      final cued = extras
          .where((v) => fires(rule.comparison, v, threshold!))
          .length;
      out.writeln(
        '| Cues on extra reps (no labelled rep) | '
        '${Proportion(cued, extras.length)} |',
      );
    }
    writeSubjectTable(
      out,
      takes,
      targetFault: fault,
      comparison: rule.comparison,
      threshold: threshold,
    );
    out
      ..writeln()
      ..writeln(
        'Kappa compares "flagged" with "has `$fault`" over every rep; '
        'ordinary reps and reps with a different fault both count as "no". '
        '${datasetTakes ? 'Dataset reps carry the dataset authors\' correct or incorrect labels; the developer\'s takes carry the developer\'s own labels (D21).' : 'Single person (developer), developer\'s own labels (D21).'} The kappa '
        'interval is the large-sample approximation and is rough at this n'
        '${a.kappa.observed == 1 ? '; with perfect agreement its width is 0 '
                  'and not meaningful' : ''}.',
      );
  }
  stdout.write(out);
}

/// The take table: as before for the developer's takes; with subject and
/// time-matching columns when any take is a dataset fixture.
void writeTakeTable(StringBuffer out, List<TakeObservation> takes) {
  final dataset = takes.any((t) => t.matching != null);
  if (!dataset) {
    out
      ..writeln('| Take | Set | Reps counted / scripted | Used | Excluded |')
      ..writeln('| --- | --- | --- | --- | --- |');
    for (final t in takes) {
      out.writeln(
        '| ${t.name} | ${t.set?.label ?? '-'} | ${t.countedReps} / '
        '${t.expectedReps} | ${t.aligned ? 'yes' : '**no: count differs**'} | '
        '${t.excludedReps} |',
      );
    }
  } else {
    out
      ..writeln(
        '| Take | Subject | Set | Counted / labelled | Matched | Missed | '
        'Extra | In excluded reps | Used | Relabel-excluded |',
      )
      ..writeln(
        '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |',
      );
    for (final t in takes) {
      final m = t.matching;
      final used = t.aligned
          ? 'yes'
          : m == null
          ? '**no: count differs**'
          : '**no: ${m.failure}**';
      out.writeln(
        '| ${t.name} | ${t.subject} | ${t.set?.label ?? '-'} | '
        '${t.countedReps} / ${t.expectedReps} | '
        '${m == null ? (t.aligned ? t.expectedReps : '-') : m.pairs.length} | '
        '${m?.missed.length ?? '-'} | ${m?.extra ?? '-'} | '
        '${m?.inExcludedRep ?? '-'} | $used | ${t.excludedReps} |',
      );
    }
  }
  _writeMatchingNotes(out, takes);
}

void _writeMatchingNotes(StringBuffer out, List<TakeObservation> takes) {
  final unaligned = takes.where((t) => !t.aligned && t.matching == null);
  if (unaligned.isNotEmpty) {
    out
      ..writeln()
      ..writeln(
        '${unaligned.length} take(s) left out: the app counted a different '
        'number of reps from the script, so reps cannot be matched by '
        'position. Report this as a rep-counting result.',
      );
  }
  final failed = takes.where((t) => t.matching?.failed ?? false);
  if (failed.isNotEmpty) {
    out
      ..writeln()
      ..writeln(
        '${failed.length} dataset recording(s) left out because matching '
        'failed (listed above, not guessed): '
        '${[for (final t in failed) '${t.name} (${t.matching!.failure})'].join('; ')}.',
      );
  }
  final multi = [
    for (final t in takes)
      if (t.matching case final m? when m.multiOverlap.isNotEmpty)
        '${t.name}: dataset reps '
            '${[for (final i in m.multiOverlap) m.labelled[i].repetition].join(', ')}',
  ];
  if (multi.isNotEmpty) {
    out
      ..writeln()
      ..writeln(
        'Reps that overlap more than one rep on the other side; the largest '
        'overlap decided the match. Check these against the video: '
        '${multi.join('; ')}.',
      );
  }
}

/// Per-subject agreement, printed when the takes come from more than one
/// subject (sprint module D5: per subject and pooled).
void writeSubjectTable(
  StringBuffer out,
  List<TakeObservation> takes, {
  required String targetFault,
  required Comparison comparison,
  required double threshold,
}) {
  final subjects = <String, List<RepObservation>>{};
  for (final t in takes) {
    (subjects[t.subject] ??= []).addAll(t.reps);
  }
  if (subjects.length < 2) return;
  out
    ..writeln()
    ..writeln('Per subject (the table above is pooled over all of them):')
    ..writeln()
    ..writeln(
      '| Subject | Reps | Caught | Cues on ordinary | Cues on other fault | '
      'Kappa |',
    )
    ..writeln('| --- | --- | --- | --- | --- | --- |');
  for (final MapEntry(:key, :value) in subjects.entries) {
    final a = CueAgreement.of(
      value,
      targetFault: targetFault,
      comparison: comparison,
      threshold: threshold,
    );
    out.writeln(
      '| $key | ${a.total} | ${a.catchRate} | ${a.falseCueRate} | '
      '${a.otherFaultRate} | ${a.kappa} |',
    );
  }
}

/// Rep counting per recording: the app's count against the labelled count
/// (sprint module D5; pre-registration section 7).
void _count(Options o) {
  final exercise = o.exercise();
  final wanted = switch (o.require('set')) {
    'tuning' => TakeSet.tuning,
    'held-out' => TakeSet.heldOut,
    final v => throw UsageError('--set must be tuning or held-out, not "$v"'),
  };
  final anyTake = o.flags.contains('any-take');
  final out = StringBuffer()
    ..writeln('## Rep counting: ${exercise.id}, ${wanted.label} recordings')
    ..writeln()
    ..writeln(
      'For a dataset recording, "counted" is the app\'s reps outside the '
      'excluded reps\' time (matched plus extra), compared with its '
      'labelled reps; reps the app counted during an excluded rep are listed '
      'but not compared. For the developer\'s takes it is every counted rep '
      'against the script.',
    )
    ..writeln()
    ..writeln(
      '| Recording | Subject | Labelled | Counted | Difference | Matched | '
      'Missed | Extra | In excluded reps | Within ±1 |',
    )
    ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |');
  var within = 0, n = 0;
  final failures = <String>[];
  for (final file in o.fixtureFiles()) {
    final fixture = PoseFixture.decode(file.readAsStringSync());
    final TakeSet? set;
    try {
      set = TakeSet.forExercise(fixture, exercise.id);
    } on FormatException catch (e) {
      throw UsageError('${_name(file)}: ${e.message}');
    }
    if (set != wanted && !(set == null && anyTake)) {
      throw UsageError(
        '${_name(file)} is ${set?.label ?? 'in no set'}; this run reads '
        '${wanted.label} recordings only (D26, D50)',
      );
    }
    if (fixture.header.exercise != exercise.id) {
      throw UsageError(
        '${_name(file)} is a ${fixture.header.exercise} recording, not '
        '${exercise.id}',
      );
    }
    final app = countAppReps(
      exercise: exercise,
      fixture: fixture,
      nearSide: o.nearSide(),
    );
    final String cells;
    final int labelled, counted;
    if (fixture.header.dataset != null) {
      final m = matchReps(
        app,
        fixture.labels.reps,
        excluded: fixture.header.dataset!.excludedReps,
      );
      if (m.failure case final f?) failures.add('${_name(file)} ($f)');
      labelled = m.labelled.length;
      counted = m.countedOutsideExcluded;
      cells =
          '${m.pairs.length} | ${m.missed.length} | ${m.extra} | '
          '${m.inExcludedRep}';
    } else {
      labelled = fixture.labels.script.expectedRepCount;
      counted = app.length;
      cells = '- | - | - | -';
    }
    final diff = counted - labelled;
    final ok = diff.abs() <= 1;
    n++;
    if (ok) within++;
    out.writeln(
      '| ${_name(file)} | ${fixture.header.subject} | $labelled | $counted | '
      '${diff > 0 ? '+' : ''}$diff | $cells | ${ok ? 'yes' : '**no**'} |',
    );
  }
  out
    ..writeln()
    ..writeln(
      'Within ±1 rep: ${Proportion(within, n)} of recordings. '
      '${wanted == TakeSet.heldOut ? 'Pre-registered criterion for a new exercise (section 7): at least 80% of held-out recordings, the developer\'s held-out takes counted together with the dataset\'s.' : 'Tuning recordings: for choosing rep levels only, not a result.'}',
    );
  if (failures.isNotEmpty) {
    out
      ..writeln()
      ..writeln(
        'Matching failed (listed, not guessed): ${failures.join('; ')}.',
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
