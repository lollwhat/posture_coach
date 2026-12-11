// Exploratory feasibility check of a personal reference for a rep rule
// (docs/proposal-personal-target.md section 7). TUNING DATA ONLY: refuses
// any fixture whose header is not in the tuning set (developer takes by
// their notes; dataset fixtures by their header, checked against the
// REHAB24-6 subject split). Outside the pre-registered measures
// (docs/evaluation/rehab24-6-plan.md section 6); not a held-out result.
// Prints Markdown. Run from packages/coach_core.
//
//   dart run tool/personal_target.dart --exercise <exercise.json>
//       --rule <rule id> --fault <script fault> --fixed <threshold>
//       [--near-side left|right] [--t 3,5,8,10] [--glitch <value>]
//       [--existing-cue-dataset yes]
//       <tuning fixtures...>
//
// For an exercise whose cues were tuned before the dataset existed
// (existingCueExercises: split squat, wall slide) every REHAB24-6 subject
// is held out for that cue (rehab24-6-plan.md section 1), so dataset
// fixtures are refused, as in screen_candidates.dart. --existing-cue-dataset
// yes reads the tuning subjects anyway, for this new non-pre-registered
// measure only; the output states the deviation. Held-out subjects are
// refused either way.
//
// Each rep's value is the rule's per-rep statistic (for partial_depth the
// rep's lowest near-side knee angle), from observeTake: the app's smoothing,
// rep counting and phases; dataset reps matched to labelled reps by time.
// Reps are taken in time order within each recording, as one set.
//
// A rep's deviation is how far it lies past its reference in the rule's
// fault direction (for `greaterThan`, value minus reference: degrees
// shallower). The rep is flagged when the deviation is greater than T.
// References:
//   first       the set's first measured rep; that rep is not judged.
//   median3     the median of the first three measured reps; those three
//               are not judged.
//   running     the median of every earlier measured rep in the set
//               (flagged or not); the first rep is not judged.
// The fixed threshold (--fixed) is reported on every rep, and on the reps
// median3 judges, for a like-for-like count.
//
// T per reference is chosen from the developer's ordinary reps only: the
// smallest whole number at or above the largest deviation any developer
// ordinary rep shows (so no developer ordinary rep is flagged). Dataset
// correct reps are not used to choose T; they give the false-flag rate
// across people. --glitch replaces rep 1 of each developer take with that
// value, to show what a bad first rep does.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';

/// How a set's reference value is formed from its reps.
enum Reference {
  first('first rep'),
  median3('median of first 3'),
  running('running median of earlier reps');

  const Reference(this.label);
  final String label;
}

/// Median of a non-empty list.
double median(List<double> xs) {
  if (xs.isEmpty) throw ArgumentError('median of nothing');
  final s = [...xs]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
}

/// Each rep's deviation from its [reference], in the fault direction
/// ([faultIsGreater]: value minus reference; otherwise reference minus
/// value). `null` for a rep that is not measured, that sets the reference,
/// or that has no reference yet.
List<double?> deviations(
  List<double?> values,
  Reference reference, {
  required bool faultIsGreater,
}) {
  double dev(double v, double ref) => faultIsGreater ? v - ref : ref - v;
  final out = <double?>[];
  final earlier = <double>[];
  double? fixedRef;
  final need = switch (reference) {
    Reference.first => 1,
    Reference.median3 => 3,
    Reference.running => 0,
  };
  for (final v in values) {
    if (v == null) {
      out.add(null);
      continue;
    }
    switch (reference) {
      case Reference.running:
        out.add(earlier.isEmpty ? null : dev(v, median(earlier)));
      case Reference.first || Reference.median3:
        if (fixedRef == null) {
          out.add(null);
          if (earlier.length + 1 == need) {
            fixedRef = median([...earlier, v]);
          }
        } else {
          out.add(dev(v, fixedRef));
        }
    }
    earlier.add(v);
  }
  return out;
}

/// The smallest whole number at or above the largest of [deviations]
/// (ignoring nulls), and at least 1.
int thresholdAbove(Iterable<double?> deviations) {
  final present = [for (final d in deviations) ?d];
  if (present.isEmpty) return 1;
  return math.max(1, present.reduce(math.max).ceil());
}

/// One rep of a recording, in time order.
final class Rep {
  const Rep(this.number, this.label, this.value);
  final int number;

  /// `null` ordinary or correct; otherwise the script fault, or for a
  /// dataset fixture `incorrect`.
  final String? label;
  final double? value;
}

final class Recording {
  Recording(this.name, this.person, this.isDataset, this.reps, this.note);
  final String name;
  final String person;
  final bool isDataset;
  final List<Rep> reps;
  final String note;
}

/// Who a rep counts for in the tallies.
enum Group {
  devOrdinary('developer ordinary'),
  devTarget('developer target fault'),
  devOther('developer other fault'),
  dsCorrect('dataset correct'),
  dsIncorrect('dataset incorrect');

  const Group(this.label);
  final String label;
}

Group groupOf(Recording r, Rep rep, String fault) => r.isDataset
    ? (rep.label == null ? Group.dsCorrect : Group.dsIncorrect)
    : rep.label == null
    ? Group.devOrdinary
    : rep.label == fault
    ? Group.devTarget
    : Group.devOther;

/// Flagged / judged per group, and per person for ordinary-like groups.
final class Tally {
  final flagged = <Group, int>{};
  final judged = <Group, int>{};
  final personFlagged = <String, int>{};
  final personJudged = <String, int>{};

  void add(Group g, String person, bool flag) {
    judged.update(g, (n) => n + 1, ifAbsent: () => 1);
    if (flag) flagged.update(g, (n) => n + 1, ifAbsent: () => 1);
    if (g == Group.devOrdinary || g == Group.dsCorrect) {
      personJudged.update(person, (n) => n + 1, ifAbsent: () => 1);
      if (flag) personFlagged.update(person, (n) => n + 1, ifAbsent: () => 1);
    }
  }

  String cell(Group g) => '${flagged[g] ?? 0}/${judged[g] ?? 0}';
  String person(String p) => '${personFlagged[p] ?? 0}/${personJudged[p] ?? 0}';
}

void main(List<String> args) {
  try {
    _run(_Options.parse(args));
  } on _UsageError catch (e) {
    stderr.writeln('personal_target: ${e.message}');
    stderr.writeln('See the comment at the top of tool/personal_target.dart.');
    exitCode = 64;
  }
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
      if (!const {
        'exercise',
        'rule',
        'fault',
        'fixed',
        'near-side',
        't',
        'glitch',
        'existing-cue-dataset',
      }.contains(name)) {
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
}

double _number(String s, String option) =>
    double.tryParse(s) ?? (throw _UsageError('--$option "$s" is not a number'));

String _name(String path) => File(path).uri.pathSegments.last;
String _n(double? v) => v?.toStringAsFixed(1) ?? '-';

void _run(_Options o) {
  final exercise = ExerciseDefinition.fromJson(
    jsonDecode(File(o.require('exercise')).readAsStringSync())
        as Map<String, Object?>,
  );
  final ruleId = o.require('rule');
  final rule = exercise.rules.firstWhere(
    (r) => r.id == ruleId,
    orElse: () => throw _UsageError('no rule "$ruleId" in ${exercise.id}'),
  );
  final fault = o.require('fault');
  final fixed = _number(o.require('fixed'), 'fixed');
  final faultIsGreater = rule.comparison == Comparison.greaterThan;
  final nearSide = switch (o.values['near-side']) {
    null => null,
    'left' => Side.left,
    'right' => Side.right,
    final s => throw _UsageError('--near-side "$s"'),
  };
  final ts = [
    for (final s in (o.values['t'] ?? '3,5,8,10,12,15,20,25').split(','))
      _number(s, 't').round(),
  ];
  final glitch = switch (o.values['glitch']) {
    null => null,
    final s => _number(s, 'glitch'),
  };

  final existingCueDataset = switch (o.values['existing-cue-dataset']) {
    null => false,
    'yes' => true,
    final s => throw _UsageError('--existing-cue-dataset "$s": only "yes"'),
  };

  final recordings = <Recording>[];
  for (final path in o.paths) {
    final fixture = PoseFixture.decode(File(path).readAsStringSync());
    final TakeSet? set;
    try {
      set = TakeSet.of(fixture);
    } on FormatException catch (e) {
      throw _UsageError('${_name(path)}: ${e.message}');
    }
    if (set != TakeSet.tuning) {
      throw _UsageError(
        '${_name(path)} is ${set?.label ?? 'in no set'}; this check reads '
        'tuning data only (D50)',
      );
    }
    final isDataset = fixture.header.dataset != null;
    if (isDataset &&
        existingCueExercises.contains(exercise.id) &&
        !existingCueDataset) {
      throw _UsageError(
        '${exercise.id} was tuned on the developer\'s takes; every dataset '
        'subject is held out for its cue (rehab24-6-plan.md section 1), so '
        '${_name(path)} is not read without --existing-cue-dataset yes',
      );
    }
    final take = observeTake(
      name: _name(path),
      exercise: exercise,
      rule: rule,
      fixture: fixture,
      nearSide: isDataset ? nearSide : null,
      targetFault: isDataset ? 'incorrect' : null,
    );
    final note = isDataset
        ? (take.matching?.failed ?? true)
              ? 'matching failed'
              : '${take.reps.length} labelled reps matched'
        : take.aligned
        ? 'count ${take.countedReps} = script'
        : 'count ${take.countedReps} ≠ script ${take.expectedReps}: not used';
    recordings.add(
      Recording(
        _name(path),
        isDataset ? fixture.header.subject : 'developer',
        isDataset,
        [for (final r in take.reps) Rep(r.number, r.fault, r.statistic)],
        note,
      ),
    );
  }

  final out = StringBuffer()
    ..writeln('# Personal reference check: ${exercise.id} `${rule.id}`')
    ..writeln()
    ..writeln(
      'Exploratory, tuning data only. Deviation = how far a rep is past its '
      'reference in the fault direction (${faultIsGreater ? 'value − reference' : 'reference − value'}); '
      'flagged when deviation > T. Fixed threshold: ${rule.comparison.name} '
      '$fixed.',
    )
    ..writeln()
    ..writeln(
      existingCueDataset
          ? '**Deviation (--existing-cue-dataset yes):** ${exercise.id}\'s cue '
                'holds every REHAB24-6 subject out (rehab24-6-plan.md section '
                '1); the tuning subjects are read here for this new, '
                'non-pre-registered measure only.'
          : 'Tuning data only (D50).',
    )
    ..writeln()
    ..writeln('| Recording | Person | Reps used | Note |')
    ..writeln('| --- | --- | --- | --- |');
  for (final r in recordings) {
    out.writeln('| ${r.name} | ${r.person} | ${r.reps.length} | ${r.note} |');
  }

  // Per-rep values and deviations.
  final devs = {
    for (final ref in Reference.values)
      ref: {
        for (final r in recordings)
          r.name: deviations(
            [for (final rep in r.reps) rep.value],
            ref,
            faultIsGreater: faultIsGreater,
          ),
      },
  };
  out
    ..writeln()
    ..writeln('## Every rep, in time order')
    ..writeln()
    ..writeln(
      'value (label) and deviation from first / median3 / running. Labels: '
      'o ordinary or correct, x incorrect (dataset), otherwise the fault\'s '
      'first letter.',
    )
    ..writeln();
  for (final r in recordings) {
    out.writeln('**${r.name}** (${r.person}):');
    out.writeln();
    out.writeln('| Rep | Label | Value | first | median3 | running |');
    out.writeln('| --- | --- | --- | --- | --- | --- |');
    for (final (i, rep) in r.reps.indexed) {
      final l = switch (rep.label) {
        null => 'o',
        'incorrect' => 'x',
        final f => f[0],
      };
      out.writeln(
        '| ${rep.number} | $l | ${_n(rep.value)} | '
        '${[for (final ref in Reference.values) _n(devs[ref]![r.name]![i])].join(' | ')} |',
      );
    }
    out.writeln();
  }

  // Within-person spread of ordinary reps.
  out
    ..writeln('## Within-person spread of ordinary / correct reps')
    ..writeln()
    ..writeln(
      '| Recording | Person | n | Range | SD | Largest deviation: first | '
      'median3 | running |',
    )
    ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- |');
  final pooledSq = <double>[];
  for (final r in recordings) {
    final idx = [
      for (final (i, rep) in r.reps.indexed)
        if (rep.label == null && rep.value != null) i,
    ];
    if (idx.isEmpty) continue;
    final vs = [for (final i in idx) r.reps[i].value!];
    final mean = vs.reduce((a, b) => a + b) / vs.length;
    final ss = vs.fold(0.0, (s, v) => s + (v - mean) * (v - mean));
    final sd = vs.length > 1 ? math.sqrt(ss / (vs.length - 1)) : null;
    if (!r.isDataset && vs.length > 1) pooledSq.add(ss);
    String largest(Reference ref) {
      final d = [for (final i in idx) ?devs[ref]![r.name]![i]];
      return d.isEmpty ? '-' : _n(d.reduce(math.max));
    }

    out.writeln(
      '| ${r.name} | ${r.person} | ${vs.length} | '
      '${_n(vs.reduce(math.min))}–${_n(vs.reduce(math.max))} | ${_n(sd)} | '
      '${[for (final ref in Reference.values) largest(ref)].join(' | ')} |',
    );
  }
  final devOrdinaryN = [
    for (final r in recordings)
      if (!r.isDataset)
        r.reps.where((x) => x.label == null && x.value != null).length,
  ];
  final pooledDf = devOrdinaryN.fold(0, (s, n) => n > 1 ? s + n - 1 : s);
  if (pooledDf > 0) {
    out
      ..writeln()
      ..writeln(
        'Developer, pooled within-take SD of ordinary reps: '
        '${_n(math.sqrt(pooledSq.fold(0.0, (a, b) => a + b) / pooledDf))}.',
      );
  }

  // T per reference, from the developer's ordinary reps.
  final chosen = <Reference, int>{};
  for (final ref in Reference.values) {
    chosen[ref] = thresholdAbove([
      for (final r in recordings)
        if (!r.isDataset)
          for (final (i, rep) in r.reps.indexed)
            if (rep.label == null) devs[ref]![r.name]![i],
    ]);
  }
  out
    ..writeln()
    ..writeln(
      'T chosen from the developer\'s ordinary reps (smallest whole number at '
      'or above the largest deviation): '
      '${[for (final ref in Reference.values) '${ref.name} ${chosen[ref]}'].join(', ')}.',
    );

  Tally tally(bool Function(Recording, int) flag, {bool from4 = false}) {
    final t = Tally();
    for (final r in recordings) {
      final measuredBefore = <int>[];
      var seen = 0;
      for (final rep in r.reps) {
        if (rep.value != null) seen++;
        measuredBefore.add(seen);
      }
      for (final (i, rep) in r.reps.indexed) {
        if (rep.value == null) continue;
        if (from4 && measuredBefore[i] <= 3) continue;
        final f = flag(r, i);
        t.add(groupOf(r, rep, fault), r.person, f);
      }
    }
    return t;
  }

  Tally fixedTally({bool from4 = false}) => tally(
    (r, i) => fires(rule.comparison, r.reps[i].value, fixed),
    from4: from4,
  );
  Tally refTally(Reference ref, int t) {
    final tl = Tally();
    for (final r in recordings) {
      for (final (i, rep) in r.reps.indexed) {
        final d = devs[ref]![r.name]![i];
        if (d == null) continue;
        tl.add(groupOf(r, rep, fault), r.person, d > t);
      }
    }
    return tl;
  }

  final groups = Group.values;
  void row(String method, String t, Tally tl) => out.writeln(
    '| $method | $t | ${[for (final g in groups) tl.cell(g)].join(' | ')} |',
  );
  out
    ..writeln()
    ..writeln('## Flagged / judged')
    ..writeln()
    ..writeln(
      '| Method | T | ${[for (final g in groups) g.label].join(' | ')} |',
    )
    ..writeln('| --- | --- |${' --- |' * groups.length}');
  row('fixed, every rep', '$fixed', fixedTally());
  row('fixed, reps median3 judges', '$fixed', fixedTally(from4: true));
  for (final ref in Reference.values) {
    row(
      '${ref.label} (chosen T)',
      '${chosen[ref]}',
      refTally(ref, chosen[ref]!),
    );
  }
  for (final ref in Reference.values) {
    for (final t in ts) {
      row(ref.label, '$t', refTally(ref, t));
    }
  }

  // Per person, ordinary / correct reps.
  final people = [
    for (final p in {for (final r in recordings) r.person}) p,
  ];
  out
    ..writeln()
    ..writeln('## Ordinary / correct reps flagged, per person')
    ..writeln()
    ..writeln('| Method | T | ${people.join(' | ')} |')
    ..writeln('| --- | --- |${' --- |' * people.length}');
  void prow(String m, String t, Tally tl) => out.writeln(
    '| $m | $t | ${[for (final p in people) tl.person(p)].join(' | ')} |',
  );
  prow('fixed, every rep', '$fixed', fixedTally());
  prow('fixed, reps median3 judges', '$fixed', fixedTally(from4: true));
  for (final ref in Reference.values) {
    prow(
      '${ref.label} (chosen T)',
      '${chosen[ref]}',
      refTally(ref, chosen[ref]!),
    );
    for (final t in ts) {
      prow(ref.label, '$t', refTally(ref, t));
    }
  }

  if (glitch != null) {
    out
      ..writeln()
      ..writeln(
        '## Bad first rep: developer takes with rep 1 replaced by $glitch',
      )
      ..writeln()
      ..writeln(
        '| Reference | T | developer ordinary flagged | target fault caught |',
      )
      ..writeln('| --- | --- | --- | --- |');
    for (final ref in Reference.values) {
      for (final t in {chosen[ref]!, ...ts}) {
        var of = 0, oj = 0, tf = 0, tj = 0;
        for (final r in recordings.where((r) => !r.isDataset)) {
          if (r.reps.isEmpty) continue;
          final values = [for (final rep in r.reps) rep.value];
          values[0] = glitch;
          final d = deviations(values, ref, faultIsGreater: faultIsGreater);
          for (final (i, rep) in r.reps.indexed) {
            if (d[i] == null) continue;
            if (rep.label == null) {
              oj++;
              if (d[i]! > t) of++;
            } else if (rep.label == fault) {
              tj++;
              if (d[i]! > t) tf++;
            }
          }
        }
        out.writeln('| ${ref.label} | $t | $of/$oj | $tf/$tj |');
      }
    }
  }
  stdout.write(out);
}
