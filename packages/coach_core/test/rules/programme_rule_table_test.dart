import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import '../fixtures/format_error.dart';
import 'rules_support.dart';

void main() {
  ProgrammeRuleTable parse(void Function(Map<String, Object?> json) edit) {
    final json = demoTableJson();
    edit(json);
    return ProgrammeRuleTable.fromJson(copyJson(json));
  }

  Map exercise(Map<String, Object?> json, int i) =>
      (json['exercises']! as List)[i] as Map;

  test('loads exercises, base programmes and rules', () {
    final table = parse((_) {});
    expect(table.version, 't-7');
    expect(table.exercises.keys, hasLength(5));
    expect(table.basePrograms['a']!.map((b) => b.exerciseId), [
      'a_core1',
      'a_core2',
      'a_stretch',
    ]);
    expect(table.rules.map((r) => r.id), ['boost_a', 'extra_mobility']);
    expect(table.isPlaceholder, isFalse);
    expect(
      () => table.exercises['x'] = table.exercises['a_core1']!,
      throwsUnsupportedError,
    );
  });

  test('placeholder status shows on the table, whichever entry carries it', () {
    expect(parse((j) => j['status'] = 'placeholder').isPlaceholder, isTrue);
    expect(
      parse(
        (j) => (j['timing']! as Map)['status'] = 'placeholder',
      ).isPlaceholder,
      isTrue,
    );
    expect(
      parse((j) => exercise(j, 0)['status'] = 'placeholder').isPlaceholder,
      isTrue,
    );
    expect(
      parse(
        (j) => ((j['rules']! as List).first as Map)['status'] = 'placeholder',
      ).isPlaceholder,
      isTrue,
    );
  });

  test('estimates time from sets, reps or holds, sides, rest and setup', () {
    final table = parse((j) {
      j['timing'] = {
        'secondsPerRep': 2,
        'restSecondsBetweenSets': 10,
        'setupSecondsPerExercise': 5,
        'status': 'reviewed',
        'source': 'test',
      };
      (exercise(j, 0)['dosage'] as Map)['perSide'] = true;
    });
    final timing = table.timing;
    // 5 setup + 3 sets x (20 reps x 2 s x 2 sides) + 2 rests x 10 s.
    expect(timing.secondsFor(table.exercises['a_core1']!, 3), 265);
    // 5 setup + 1 x 30 s hold.
    expect(timing.secondsFor(table.exercises['a_stretch']!, 1), 35);
  });

  test('version must not be empty', () {
    expect(
      () => parse((j) => j['ruleTableVersion'] = ''),
      throwsA(formatError('version')),
    );
  });

  test('reasons must not be empty (RE-2)', () {
    expect(
      () => parse(
        (j) =>
            (((j['basePrograms']! as Map)['a'] as List).first
                    as Map)['reason'] =
                '',
      ),
      throwsA(formatError('reason')),
    );
    expect(
      () => parse((j) => ((j['rules']! as List).first as Map)['reason'] = '  '),
      throwsA(formatError('reason')),
    );
    expect(
      () => parse((j) => ((j['rules']! as List).first as Map).remove('reason')),
      throwsFormatException,
    );
  });

  test('dosage needs reps or a hold, not both, and sane set counts', () {
    for (final dosage in [
      {'sets': 2, 'minSets': 1},
      {'sets': 2, 'minSets': 1, 'reps': 8, 'holdSeconds': 20},
      {'sets': 2, 'minSets': 1, 'reps': 0},
      {'sets': 1, 'minSets': 2, 'reps': 8},
      {'sets': 2, 'minSets': 0, 'reps': 8},
      {'sets': 2.5, 'minSets': 1, 'reps': 8},
    ]) {
      expect(
        () => parse((j) => exercise(j, 0)['dosage'] = dosage),
        throwsFormatException,
        reason: '$dosage',
      );
    }
  });

  test('repeated or unknown ids are rejected', () {
    expect(
      () => parse((j) => exercise(j, 1)['id'] = 'a_core1'),
      throwsA(formatError('repeats')),
    );
    expect(
      () => parse((j) => ((j['rules']! as List)[1] as Map)['id'] = 'boost_a'),
      throwsA(formatError('repeats')),
    );
    expect(
      () => parse(
        (j) => ((j['basePrograms']! as Map)['b'] as List).add({
          'exercise': 'nope',
          'reason': 'Because you said B.',
        }),
      ),
      throwsA(formatError('unknown')),
    );
  });

  test('a base programme lists only its own region, once each, and is not '
      'empty', () {
    Map<String, Object?> entry(String id) => {
      'exercise': id,
      'reason': 'Because you said B.',
    };
    List base(Map<String, Object?> j) =>
        (j['basePrograms']! as Map)['b'] as List;
    expect(
      () => parse((j) => base(j).add(entry('a_core1'))),
      throwsA(formatError('another region')),
    );
    expect(
      () => parse((j) => base(j).add(entry('b_core'))),
      throwsA(formatError('repeats')),
    );
    expect(() => parse((j) => base(j).clear()), throwsA(formatError('empty')));
  });

  test('malformed files are rejected', () {
    expect(() => ProgrammeRuleTable.parse('not json'), throwsFormatException);
    expect(() => parse((j) => j.remove('timing')), throwsFormatException);
    expect(() => parse((j) => j['status'] = 'done'), throwsFormatException);
    expect(
      () => parse((j) => exercise(j, 0)['block'] = 'cardio'),
      throwsFormatException,
    );
  });
}
