import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';
import 'dataset_fixtures.dart';

// Sprint module D5: dataset fixtures in the evaluation library and in
// tool/evaluate.dart and tool/screen_candidates.dart. All fixtures are
// hand-made (dataset_fixtures.dart); no dataset landmarks are committed.

void main() {
  late ExerciseDefinition splitSquat;
  late FormRule partialDepth;
  setUpAll(() async {
    splitSquat = (await loadShipped()).exercises['split_squat']!;
    partialDepth = splitSquat.rules.singleWhere((r) => r.id == 'partial_depth');
  });

  // Rep 1 is performed but excluded (half-profile); then correct, incorrect
  // (shallow: lowest knee angle 118, above the 110 threshold), correct. The
  // app counts four reps; by script position it would pair app rep 1 with
  // the first labelled rep and shift every label by one.
  const performed = <PerformedRep>[
    (bottom: 85, correct: null),
    (bottom: 85, correct: true),
    (bottom: 118, correct: false),
    (bottom: 85, correct: true),
  ];

  PoseFixture fixture({
    int person = 4,
    EvaluationSet set = EvaluationSet.heldOut,
    String notes = '',
  }) => datasetSplitSquat(
    person: person,
    set: set,
    reps: performed,
    notes: notes,
  );

  group('observeTake on a dataset fixture', () {
    test('the app counts every performed rep', () {
      expect(
        countAppReps(
          exercise: splitSquat,
          fixture: fixture(),
          nearSide: Side.right,
        ).length,
        4,
      );
    });

    TakeObservation observe(PoseFixture f) => observeTake(
      name: 'synthetic',
      exercise: splitSquat,
      rule: partialDepth,
      fixture: f,
      nearSide: Side.right,
      targetFault: 'partialDepth',
    );

    test('reps are matched by time overlap, not position', () {
      final t = observe(fixture());
      expect(t.aligned, isTrue);
      expect(t.countedReps, 4);
      expect(t.expectedReps, 3);
      expect(t.matching!.pairs, {0: 1, 1: 2, 2: 3});
      expect(t.matching!.inExcludedRep, 1);
      expect(t.matching!.extra, 0);
      // The shallow rep's statistic lands on the incorrect label.
      expect(
        [for (final r in t.reps) r.statistic! > 110],
        [false, true, false],
      );
    });

    test('incorrect reps are the positives; correct reps are ordinary', () {
      final t = observe(fixture());
      expect([for (final r in t.reps) r.fault], [null, 'partialDepth', null]);
      final a = CueAgreement.of(
        t.reps,
        targetFault: 'partialDepth',
        comparison: partialDepth.comparison,
        threshold: partialDepth.threshold!,
      );
      expect(a.caught, 1);
      expect(a.missed, 0);
      expect(a.falseOnOrdinary, 0);
      expect(a.cleanOrdinary, 2);
      expect(a.other, 0);
    });

    test('a dataset fixture needs the target fault', () {
      expect(
        () => observeTake(
          name: 'synthetic',
          exercise: splitSquat,
          rule: partialDepth,
          fixture: fixture(),
          nearSide: Side.right,
        ),
        throwsArgumentError,
      );
    });

    test('a relabel on a dataset fixture is refused', () {
      expect(
        () => observeTake(
          name: 'synthetic',
          exercise: splitSquat,
          rule: partialDepth,
          fixture: fixture(),
          nearSide: Side.right,
          targetFault: 'partialDepth',
          relabel: RepRelabel(exclude: {1}, reason: 'x'),
        ),
        throwsArgumentError,
      );
    });

    test('the subject is carried for per-subject figures', () {
      expect(observe(fixture(person: 7)).subject, 'rehab24-6:7');
    });
  });

  group('TakeSet.of', () {
    test('reads the dataset header set', () {
      expect(TakeSet.of(fixture()), TakeSet.heldOut);
      expect(
        TakeSet.of(fixture(person: 3, set: EvaluationSet.tuning)),
        TakeSet.tuning,
      );
    });

    test('a header set that disagrees with the subject split is refused', () {
      // Person 4 is held out in the pre-registration.
      expect(
        () => TakeSet.of(fixture(person: 4, set: EvaluationSet.tuning)),
        throwsFormatException,
      );
      expect(
        () => TakeSet.of(fixture(person: 3, set: EvaluationSet.heldOut)),
        throwsFormatException,
      );
    });

    test('a dataset other than REHAB24-6 has no split and is refused', () {
      final f = fixture();
      final d = f.header.dataset!;
      final other = PoseFixture.decode(
        f.encode().replaceFirst('"name": "${d.name}"', '"name": "OTHER"'),
      );
      expect(other.header.dataset!.name, 'OTHER');
      expect(() => TakeSet.of(other), throwsFormatException);
    });

    test('a person not in the split is refused', () {
      expect(() => TakeSet.of(fixture(person: 11)), throwsFormatException);
    });

    test('notes that name the other set are refused', () {
      expect(
        () => TakeSet.of(fixture(notes: 'tuning set')),
        throwsFormatException,
      );
      expect(TakeSet.of(fixture(notes: 'held-out set')), TakeSet.heldOut);
    });

    test('the split is the one committed in the pre-registration', () {
      expect(
        [
          for (final e in rehab24_6Split.entries)
            if (e.value == TakeSet.tuning) e.key,
        ]..sort(),
        [1, 2, 3, 5, 6],
      );
      expect(
        [
          for (final e in rehab24_6Split.entries)
            if (e.value == TakeSet.heldOut) e.key,
        ]..sort(),
        [4, 7, 8, 9, 10],
      );
    });

    test('the developer\'s takes still use their notes', () {
      final f = PoseFixture.decode(
        File(
          'test/fixtures/recorded/'
          'split_squat_side_v2_front_developer_20261128T094034Z.json',
        ).readAsStringSync(),
      );
      expect(TakeSet.of(f), TakeSet.fromNotes(f.header.notes));
      expect(TakeSet.of(f), TakeSet.heldOut);
    });
  });

  group('TakeSet.forExercise (module D7)', () {
    final tuningSubject = fixture(person: 3, set: EvaluationSet.tuning);

    test('an existing exercise reads every dataset subject as held-out', () {
      for (final id in existingCueExercises) {
        expect(TakeSet.forExercise(tuningSubject, id), TakeSet.heldOut);
        expect(TakeSet.forExercise(fixture(), id), TakeSet.heldOut);
      }
    });

    test('a new exercise keeps the subject split', () {
      expect(TakeSet.forExercise(tuningSubject, 'squat'), TakeSet.tuning);
      expect(TakeSet.forExercise(fixture(), 'squat'), TakeSet.heldOut);
    });

    test('the header is still checked against the split', () {
      expect(
        () => TakeSet.forExercise(
          fixture(person: 4, set: EvaluationSet.tuning),
          'split_squat',
        ),
        throwsFormatException,
      );
    });

    test('the developer\'s takes still use their notes', () {
      final f = PoseFixture.decode(
        File(
          'test/fixtures/recorded/'
          'split_squat_side_v2_front_developer_20261128T093940Z.json',
        ).readAsStringSync(),
      );
      // Take 1 of 6, a tuning take: the developer's own split stays.
      expect(TakeSet.forExercise(f, 'split_squat'), TakeSet.tuning);
    });

    test('observeTake reports the set it was read in', () {
      final t = observeTake(
        name: 'synthetic',
        exercise: splitSquat,
        rule: partialDepth,
        fixture: tuningSubject,
        nearSide: Side.right,
        targetFault: 'partial_depth',
      );
      expect(t.set, TakeSet.heldOut);
    });
  });

  group('tools on dataset fixtures (run as a process)', () {
    late Directory dir;
    late String tuning, heldOut, newExercise;
    late String ssTuning, ssHeldOut;
    setUpAll(() {
      dir = Directory.systemTemp.createTempSync('d5_eval_');
      newExercise = '${dir.path}/squat.json';
      File(newExercise).writeAsStringSync(newExerciseJson());
      PoseFixture squat(int person, EvaluationSet set) => datasetSplitSquat(
        person: person,
        set: set,
        reps: performed,
        exercise: 'squat',
      );
      tuning = '${dir.path}/tuning_p3.json';
      heldOut = '${dir.path}/heldout_p4.json';
      File(tuning).writeAsStringSync(squat(3, EvaluationSet.tuning).encode());
      File(heldOut).writeAsStringSync(squat(4, EvaluationSet.heldOut).encode());
      ssTuning = '${dir.path}/ss_tuning_p3.json';
      ssHeldOut = '${dir.path}/ss_heldout_p4.json';
      File(ssTuning).writeAsStringSync(
        fixture(person: 3, set: EvaluationSet.tuning).encode(),
      );
      File(ssHeldOut).writeAsStringSync(fixture().encode());
    });
    tearDownAll(() => dir.deleteSync(recursive: true));

    const splitSquat = '../../assets/exercises/split_squat.json';

    Future<ProcessResult> evaluate(List<String> args) => Process.run(
      Platform.resolvedExecutable,
      ['run', 'tool/evaluate.dart', ...args],
    );

    List<String> cue(String command, String exercise, List<String> files) => [
      command,
      '--exercise',
      exercise,
      '--rule',
      'partial_depth',
      '--near-side',
      'right',
      ...files,
    ];

    test('`tune` refuses a held-out subject', () async {
      final r = await evaluate(cue('tune', newExercise, [tuning, heldOut]));
      expect(r.exitCode, 64, reason: '${r.stdout}');
      expect(r.stderr, contains('heldout_p4.json is held-out'));
    });

    test('`tune` reads tuning subjects for a new exercise', () async {
      final r = await evaluate(cue('tune', newExercise, [tuning]));
      expect(r.exitCode, 0, reason: '${r.stderr}');
      expect(r.stdout, contains('Chosen threshold'));
    });

    test('`tune` never reads dataset fixtures for an existing exercise, '
        'whose subjects are all held out', () async {
      final r = await evaluate(cue('tune', splitSquat, [ssTuning]));
      expect(r.exitCode, 64, reason: '${r.stdout}');
      expect(r.stderr, contains('every dataset subject is held out'));
    });

    test('`evaluate` refuses a tuning subject', () async {
      final r = await evaluate(cue('evaluate', newExercise, [heldOut, tuning]));
      expect(r.exitCode, 64, reason: '${r.stdout}');
      expect(r.stderr, contains('tuning_p3.json is tuning'));
    });

    test('a relabel sidecar on a dataset fixture is refused', () async {
      final f = '${dir.path}/relabelled_p7.json';
      File(f).writeAsStringSync(fixture(person: 7).encode());
      File(
        '${dir.path}/relabelled_p7.relabel.json',
      ).writeAsStringSync('{"reason": "x", "exclude": [1]}');
      final r = await evaluate(cue('evaluate', splitSquat, [f]));
      expect(r.exitCode, 64, reason: '${r.stdout}');
      expect(r.stderr, contains('not supported on dataset fixtures'));
    });

    test('`evaluate` reports matched dataset reps, pooled and per '
        'subject', () async {
      final p7 = '${dir.path}/heldout_p7.json';
      File(p7).writeAsStringSync(fixture(person: 7).encode());
      final r = await evaluate(cue('evaluate', splitSquat, [ssHeldOut, p7]));
      expect(r.exitCode, 0, reason: '${r.stderr}');
      final out = r.stdout as String;
      expect(
        out,
        contains(
          '| ss_heldout_p4.json | rehab24-6:4 | held-out | 4 / 3 '
          '| 3 | 0 | 0 | 1 | yes | 0 |',
        ),
      );
      expect(
        out,
        contains(
          '| Labelled deviations caught (D26 a); a lower '
          'bound on dataset reps | 2/2 ',
        ),
      );
      expect(out, contains('| Cues on ordinary reps (D26 b) | 0/4 '));
      expect(out, contains('| rehab24-6:4 | 3 | 1/1 '));
      expect(out, contains('| rehab24-6:7 | 3 | 1/1 '));
    });

    test('`count` compares counted with labelled reps', () async {
      final r = await evaluate([
        'count',
        '--exercise',
        splitSquat,
        '--set',
        'held-out',
        '--near-side',
        'right',
        ssHeldOut,
      ]);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      // Four reps counted, one of them during the excluded rep: three
      // compared with three labelled.
      expect(
        r.stdout,
        contains(
          '| ss_heldout_p4.json | rehab24-6:4 | 3 | 3 | 0 | 3 | 0 | 0 | '
          '1 | yes |',
        ),
      );
    });

    test('`count` refuses the other set, both ways', () async {
      // A new exercise: an existing one reads every subject as held-out.
      for (final (set, file) in [('held-out', tuning), ('tuning', heldOut)]) {
        final r = await evaluate([
          'count',
          '--exercise',
          newExercise,
          '--set',
          set,
          '--near-side',
          'right',
          file,
        ]);
        expect(r.exitCode, 64, reason: '$set: ${r.stdout}');
        expect(r.stderr, contains('reads $set recordings only'));
      }
    });

    Future<ProcessResult> screen(String exercise, List<String> files) async {
      final candidates = '${dir.path}/candidates.json';
      File(candidates).writeAsStringSync(
        '{"fault": "partialDepth", "candidates": [{"id": "depth", '
        '"evaluation": "repMinimum", "phases": "peak", "measurement": '
        '{"type": "jointAngle", "points": ["hip", "knee", "ankle"], '
        '"side": "near"}, "comparison": "greaterThan"}]}',
      );
      return Process.run(Platform.resolvedExecutable, [
        'run',
        'tool/screen_candidates.dart',
        'screen',
        '--exercise',
        exercise,
        '--candidates',
        candidates,
        ...files,
      ]);
    }

    // Module D7: an existing exercise was tuned on the developer, so every
    // dataset subject is held out for it, tuning-split subjects included.
    test('`evaluate` reads a tuning-split subject as held-out for an '
        'existing exercise', () async {
      final r = await evaluate(cue('evaluate', splitSquat, [ssTuning]));
      expect(r.exitCode, 0, reason: '${r.stderr}');
      expect(
        r.stdout,
        contains('| ss_tuning_p3.json | rehab24-6:3 | held-out |'),
      );
    });

    test('`count` reads every subject as held-out for an existing exercise, '
        'and refuses them as tuning', () async {
      Future<ProcessResult> count(String set) => evaluate([
        'count',
        '--exercise',
        splitSquat,
        '--set',
        set,
        '--near-side',
        'right',
        ssTuning,
        ssHeldOut,
      ]);
      final held = await count('held-out');
      expect(held.exitCode, 0, reason: '${held.stderr}');
      expect(held.stdout, contains('| ss_tuning_p3.json | rehab24-6:3 | 3 |'));
      final tuned = await count('tuning');
      expect(tuned.exitCode, 64, reason: '${tuned.stdout}');
      expect(tuned.stderr, contains('ss_tuning_p3.json is held-out'));
    });

    test('`screen` refuses a held-out subject', () async {
      final r = await screen(newExercise, [tuning, heldOut]);
      expect(r.exitCode, 64, reason: '${r.stdout}');
      expect(r.stderr, contains('heldout_p4.json is held-out'));
    });

    test('`screen` never reads dataset fixtures for an existing '
        'exercise', () async {
      final r = await screen(splitSquat, [ssTuning]);
      expect(r.exitCode, 64, reason: '${r.stdout}');
      expect(r.stderr, contains('every dataset subject is held out'));
    });
  });
}
