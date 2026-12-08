// Screens candidate per-rep measurements for one fault on TUNING takes
// (O3, D26, D33), and lists which cue the app would speak on each rep of
// any takes once a rule is frozen in an exercise file (D34). Prints
// Markdown. Run from packages/coach_core.
//
//   dart run tool/screen_candidates.dart screen --exercise <exercise.json>
//       --candidates <candidates.json> [--detail <id>] <tuning fixtures...>
//     For each candidate in the file, the per-rep statistic (the value a
//     rule compares with its threshold, from ruleStatistics) on every rep,
//     its range for ordinary reps and for each scripted fault, and the
//     threshold Youden's J would choose (D33). Refuses held-out takes
//     (dataset fixtures: by their header set, checked against the subject
//     split; their reps are matched by time, incorrect reps as positives).
//     --detail prints one candidate's value on every rep.
//
//   dart run tool/screen_candidates.dart spoken --exercise <exercise.json>
//       <fixtures...>
//     Runs the app's CoachingSession with the exercise as written (its
//     thresholds, priorities and cues) and lists, for each rep, the script
//     label, the rules that flagged it and the cue spoken at its end.
//     Takes whose count differs from the script are listed, not matched.
//
// Candidates file: see tool/wall_slide_range_candidates.json. Each
// candidate is a form rule (evaluation, measurement, comparison) built from
// the measurement types the code already has, read over "peak" (the rep's
// phases above the top level) or "start" (those plus the top phase before
// the rep). A "difference" candidate subtracts two other candidates' rep
// values; it is analysis only, since no rule evaluation in the app does
// that.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';

void main(List<String> args) {
  if (args.isEmpty) return _usage();
  try {
    final o = _Options.parse(args.skip(1).toList());
    switch (args.first) {
      case 'screen':
        _screen(o);
      case 'spoken':
        _spoken(o);
      default:
        _usage();
    }
  } on _UsageError catch (e) {
    stderr.writeln('screen_candidates: ${e.message}');
    exitCode = 64;
  }
}

void _usage() {
  stderr.writeln(
    'Usage: dart run tool/screen_candidates.dart <screen|spoken> '
    '--exercise <exercise.json> [--candidates <file>] [--detail <id>] '
    '<fixtures...>\nSee the comment at the top of the file.',
  );
  exitCode = 64;
}

final class _UsageError implements Exception {
  _UsageError(this.message);
  final String message;
}

final class _Options {
  _Options(this.values, this.paths);

  factory _Options.parse(List<String> args) {
    final values = <String, String>{};
    final paths = <String>[];
    for (var i = 0; i < args.length; i++) {
      final a = args[i];
      if (!a.startsWith('--')) {
        paths.add(a);
        continue;
      }
      final name = a.substring(2);
      if (!const {'exercise', 'candidates', 'detail'}.contains(name)) {
        throw _UsageError('unknown option --$name');
      }
      if (i + 1 >= args.length) throw _UsageError('--$name needs a value');
      values[name] = args[++i];
    }
    if (paths.isEmpty) throw _UsageError('no fixtures given');
    return _Options(values, paths);
  }

  final Map<String, String> values;
  final List<String> paths;

  String require(String name) =>
      values[name] ?? (throw _UsageError('--$name is required'));

  Map<String, Object?> json(String name) =>
      jsonDecode(File(require(name)).readAsStringSync())
          as Map<String, Object?>;
}

String _name(String path) => File(path).uri.pathSegments.last;

String _n(double? v) => v?.toStringAsFixed(2) ?? '-';

/// One take's labels (script faults, or a relabel sidecar's) by rep.
({PoseFixture fixture, List<String?> faults, RepRelabel? relabel}) _load(
  String path,
) {
  final fixture = PoseFixture.decode(File(path).readAsStringSync());
  final sidecar = File(path.replaceFirst(RegExp(r'\.json$'), '.relabel.json'));
  if (fixture.header.dataset != null && sidecar.existsSync()) {
    throw _UsageError(
      '${_name(sidecar.path)}: relabel sidecars are not supported on dataset '
      'fixtures',
    );
  }
  final relabel = sidecar.existsSync()
      ? RepRelabel.fromJson(
          jsonDecode(sidecar.readAsStringSync()) as Map<String, Object?>,
        )
      : null;
  return (
    fixture: fixture,
    faults: fixture.labels.script.repFaults,
    relabel: relabel,
  );
}

const _peak = ['descending', 'bottom', 'ascending'];
const _start = ['top', 'descending', 'bottom', 'ascending'];

/// Builds the exercise with [candidate] added to its rules, so the rule goes
/// through the same parsing and validation as shipped data. The other rules
/// do not affect the candidate's statistic.
(ExerciseDefinition, FormRule) _withCandidate(
  Map<String, Object?> exerciseJson,
  Map<String, Object?> candidate,
) {
  final cueId = (exerciseJson['cues']! as Map<String, Object?>).keys.first;
  final ruleJson = <String, Object?>{
    'id': candidate['id'],
    'evaluation': candidate['evaluation'],
    'activePhases': switch (candidate['phases']) {
      'peak' => _peak,
      'start' => _start,
      final p => throw _UsageError('${candidate['id']}: phases "$p"'),
    },
    'measurement': candidate['measurement'],
    'comparison': candidate['comparison'],
    'threshold': null,
    'minDurationMs': null,
    'coolDownMs': null,
    'priority': 1,
    'cue': cueId,
    'highlight': <Object?>[],
    'status': 'provisional',
    'source': 'Candidate under screening (tool/screen_candidates.dart).',
  };
  final exercise = ExerciseDefinition.fromJson({
    ...exerciseJson,
    'rules': [...exerciseJson['rules']! as List<Object?>, ruleJson],
  });
  return (exercise, exercise.rules.last);
}

void _screen(_Options o) {
  final exerciseJson = o.json('exercise');
  final file = o.json('candidates');
  final fault = file['fault']! as String;
  final candidates = [
    for (final c in file['candidates']! as List<Object?>)
      c! as Map<String, Object?>,
  ];

  final takes = [for (final p in o.paths) (path: p, take: _load(p))];
  for (final t in takes) {
    final TakeSet? set;
    try {
      set = TakeSet.of(t.take.fixture);
    } on FormatException catch (e) {
      throw _UsageError('${_name(t.path)}: ${e.message}');
    }
    if (set != TakeSet.tuning) {
      throw _UsageError(
        '${_name(t.path)} is ${set?.label ?? 'in no set'}; `screen` reads '
        'tuning takes only (D26)',
      );
    }
    final id = exerciseJson['id'];
    if (t.take.fixture.header.dataset != null &&
        existingCueExercises.contains(id)) {
      throw _UsageError(
        '$id was tuned on the developer\'s takes; every dataset subject is '
        'held out for it (rehab24-6-plan.md section 1), so `screen` does not '
        'read ${_name(t.path)}',
      );
    }
  }

  // Per candidate: one list of reps per take (empty when the count differs).
  final reps = <String, List<List<RepObservation>>>{};
  final counts = <String, List<int>>{};
  final used = <String, List<bool>>{};
  for (final c in candidates) {
    final id = c['id']! as String;
    if (c['difference'] case final List<Object?> pair) {
      if (pair.length != 2 || !pair.every(reps.containsKey)) {
        throw _UsageError(
          '$id: "difference" needs two candidate ids defined earlier in the '
          'file, got $pair',
        );
      }
      final a = reps[pair[0]]!, b = reps[pair[1]]!;
      reps[id] = [
        for (var t = 0; t < takes.length; t++)
          [
            for (var i = 0; i < a[t].length; i++)
              RepObservation(
                number: a[t][i].number,
                fault: a[t][i].fault,
                statistic: switch ((a[t][i].statistic, b[t][i].statistic)) {
                  (final double x, final double y) => x - y,
                  _ => null,
                },
              ),
          ],
      ];
      continue;
    }
    final (exercise, rule) = _withCandidate(exerciseJson, c);
    final observed = [
      for (final t in takes)
        observeTake(
          name: _name(t.path),
          exercise: exercise,
          rule: rule,
          fixture: t.take.fixture,
          relabel: t.take.relabel,
          targetFault: fault,
        ),
    ];
    reps[id] = [for (final t in observed) t.reps];
    counts[id] = [for (final t in observed) t.countedReps];
    used[id] = [for (final t in observed) t.aligned];
  }

  if (counts.isEmpty) throw _UsageError('no measured candidate in the file');
  final first = counts.values.first;
  final firstUsed = used.values.first;
  final out = StringBuffer()
    ..writeln(
      '## Candidate screen for `$fault` on ${takes.length} tuning takes',
    )
    ..writeln()
    ..writeln('| Take | Reps counted / scripted | Used |')
    ..writeln('| --- | --- | --- |');
  for (var t = 0; t < takes.length; t++) {
    final scripted = takes[t].take.faults.length;
    final dataset = takes[t].take.fixture.header.dataset != null;
    out.writeln(
      '| ${_name(takes[t].path)} | ${first[t]} / $scripted'
      '${dataset ? ' labelled' : ''} | '
      '${firstUsed[t] ? (dataset ? 'yes, matched by time' : 'yes') : (dataset ? '**no: matching failed**' : '**no: count differs**')} |',
    );
  }
  if (takes.any((t) => t.take.fixture.header.dataset != null)) {
    out
      ..writeln()
      ..writeln(
        'Dataset fixtures: labelled reps matched to the app\'s reps by time '
        'overlap; their incorrect reps stand for `$fault` (D50(d)) and '
        'their correct reps are ordinary.',
      );
  }

  final labels = <String?>{
    for (final take in reps.values.first)
      for (final r in take) r.fault,
  }.toList()..sort((a, b) => (a ?? '').compareTo(b ?? ''));
  String range(Iterable<RepObservation> rs) {
    final v = [for (final r in rs) ?r.statistic]..sort();
    final missing = rs.length - v.length;
    if (v.isEmpty) return '- (n ${rs.length})';
    return '${_n(v.first)} to ${_n(v.last)} (n ${v.length}'
        '${missing == 0 ? '' : ', $missing not measured'})';
  }

  out
    ..writeln()
    ..writeln(
      'Range of each candidate\'s per-rep value, by script label. '
      '"Fires" is the comparison fixed in the candidates file. The '
      'threshold is the one Youden\'s J chooses on these reps (D33: every '
      'rep without `$fault` is negative; ties go to fewer flagged '
      'negatives). J = 1 means the target reps separate completely.',
    )
    ..writeln()
    ..writeln(
      '| Candidate | Fires | '
      '${[for (final l in labels) l ?? 'ordinary'].join(' | ')} | '
      'Youden threshold | J | Caught | Negatives flagged |',
    )
    ..writeln(
      '| --- | --- |${' --- |' * labels.length} --- | --- | --- | --- |',
    );
  for (final c in candidates) {
    final id = c['id']! as String;
    final all = [for (final take in reps[id]!) ...take];
    final comparison = Comparison.fromName(c['comparison']! as String);
    String tuned;
    try {
      final t = tuneThreshold(
        all,
        targetFault: fault,
        comparison: comparison,
      ).chosen;
      final a = t.agreement;
      tuned =
          '${t.threshold.toStringAsFixed(3)} | ${a.youden!.toStringAsFixed(2)}'
          ' | ${a.caught}/${a.positives} | '
          '${a.falseOnOrdinary + a.firedOnOther}/${a.negatives}';
    } on ArgumentError catch (e) {
      tuned = '- | - | - | ${e.message}';
    }
    out.writeln(
      '| `$id`${c.containsKey('difference') ? ' (analysis only)' : ''} | '
      '${comparison.name} | '
      '${[for (final l in labels) range(all.where((r) => r.fault == l))].join(' | ')}'
      ' | $tuned |',
    );
  }

  if (o.values['detail'] case final id?) {
    final rs =
        reps[id] ?? (throw _UsageError('no candidate "$id" in the file'));
    // Columns are script positions, so an excluded rep leaves a gap rather
    // than shifting the later reps.
    final scripted = takes.map((t) => t.take.faults.length).reduce(math.max);
    out
      ..writeln()
      ..writeln('### `$id` on every rep')
      ..writeln()
      ..writeln(
        '| Take | ${[for (var i = 1; i <= scripted; i++) '$i'].join(' | ')} |',
      )
      ..writeln('| --- |${' --- |' * scripted}');
    for (var t = 0; t < takes.length; t++) {
      final byNumber = {for (final r in rs[t]) r.number: r};
      final cells = [
        for (var n = 1; n <= scripted; n++)
          switch (byNumber[n]) {
            null => rs[t].isEmpty ? 'count differs' : 'excluded',
            final r =>
              '${_n(r.statistic)}'
                  '${r.fault == null ? '' : ' ${_abbrev(r.fault!)}'}',
          },
      ];
      out.writeln('| ${_name(takes[t].path)} | ${cells.join(' | ')} |');
    }
  }
  stdout.write(out);
}

/// Marks a faulty rep in the detail table by the fault's first letter.
String _abbrev(String fault) => '(${fault[0]})';

void _spoken(_Options o) {
  final exercise = ExerciseDefinition.fromJson(o.json('exercise'));
  final out = StringBuffer()
    ..writeln('## Per-rep flags and spoken cue: ${exercise.id}')
    ..writeln()
    ..writeln(
      'Rules as written in `${_name(o.require('exercise'))}`: '
      '${[for (final r in exercise.rules) '`${r.id}` (priority ${r.priority}, threshold ${r.threshold ?? 'none, disabled'})'].join(', ')}. '
      'Only the highest-priority (lowest number) flagged rule is spoken '
      '(D34).',
    )
    ..writeln()
    ..writeln('| Take | Set | Rep | Script label | Flagged | Spoken cue |')
    ..writeln('| --- | --- | --- | --- | --- | --- |');
  for (final path in o.paths) {
    final take = _load(path);
    if (take.fixture.header.dataset != null) {
      throw _UsageError(
        '${_name(path)} is a dataset fixture; `spoken` matches reps by '
        'position, so it reads the developer\'s takes only',
      );
    }
    final set = TakeSet.fromNotes(take.fixture.header.notes)?.label ?? '-';
    final session = CoachingSession(exercise: exercise);
    final results = <(RepResult, Cue?)>[];
    for (final frame in take.fixture.frames) {
      final r = session.addFrame(frame);
      if (r.completedRep case final rep?) results.add((rep, r.cue));
    }
    if (results.length != take.faults.length) {
      out.writeln(
        '| ${_name(path)} | $set | - | **count differs: ${results.length} '
        'of ${take.faults.length}** | - | - |',
      );
      continue;
    }
    for (final (i, (rep, cue)) in results.indexed) {
      final n = i + 1;
      if (take.relabel?.exclude.contains(n) ?? false) continue;
      final label = (take.relabel?.relabel.containsKey(n) ?? false)
          ? take.relabel!.relabel[n]
          : take.faults[i];
      out.writeln(
        '| ${_name(path)} | $set | $n | ${label ?? 'ordinary'} | '
        '${rep.flaggedRules.isEmpty ? '-' : rep.flaggedRules.join(', ')} | '
        '${cue == null ? '-' : '${cue.ruleId}: "${cue.text}" (${cue.kind.name})'} |',
      );
    }
  }
  stdout.write(out);
}
