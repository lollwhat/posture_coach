import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

Dose _reps([int sets = 2]) => Dose(sets: sets, reps: 10, restSeconds: 30);
Dose _hold() => Dose(sets: 1, holdSeconds: 20, restSeconds: 30);

/// The routine builder's draft (R4, RO-2).
void main() {
  test('an empty draft cannot be saved until it has a name and a step', () {
    var d = RoutineDraft.empty();
    expect(d.canSave, isFalse);
    expect(() => d.toRoutine(), throwsStateError);
    d = d.withName('   ');
    expect(d.nameAllowed, isFalse);
    d = d.add('wall_slide', _reps());
    expect(d.canSave, isFalse);
    d = d.withName('  Morning  ');
    expect(d.canSave, isTrue);
    final r = d.toRoutine();
    expect(r.name, 'Morning');
    expect(r.id, 0);
    expect(r.isPreset, isFalse);
    expect(r.steps, [RoutineStep(exerciseId: 'wall_slide', dose: _reps())]);
  });

  test('a name over the limit cannot be saved', () {
    final d = RoutineDraft.empty()
        .add('wall_slide', _reps())
        .withName('x' * (Routine.maxNameLength + 1));
    expect(d.nameAllowed, isFalse);
    expect(d.canSave, isFalse);
  });

  test('add stops at the step limit', () {
    var d = RoutineDraft.empty();
    for (var i = 0; i < Routine.maxSteps; i++) {
      d = d.add('wall_slide', _reps());
    }
    expect(d.canAdd, isFalse);
    expect(() => d.add('wall_slide', _reps()), throwsStateError);
  });

  test('remove, change a dose and move a step', () {
    var d = RoutineDraft.empty()
        .withName('R')
        .add('a', _reps())
        .add('b', _reps())
        .add('c', _hold());
    d = d.withDose(1, _reps(4));
    expect(d.steps[1].dose.sets, 4);
    expect(() => d.withDose(2, _reps()), throwsArgumentError);
    d = d.move(0, 2);
    expect([for (final s in d.steps) s.exerciseId], ['b', 'c', 'a']);
    d = d.move(2, 0);
    expect([for (final s in d.steps) s.exerciseId], ['a', 'b', 'c']);
    d = d.remove(1);
    expect([for (final s in d.steps) s.exerciseId], ['a', 'c']);
    expect(() => d.remove(5), throwsRangeError);
  });

  test('editing a stored routine keeps its id', () {
    final stored = Routine(
      id: 4,
      name: 'Evening',
      steps: [RoutineStep(exerciseId: 'a', dose: _reps())],
    );
    final d = RoutineDraft.of(stored);
    expect(d.presetId, isNull);
    expect(d.toRoutine().id, 4);
    expect(d.differsFrom(RoutineDraft.of(stored)), isFalse);
    expect(d.withName('Evening ').differsFrom(d), isFalse);
    expect(d.withName('Later').differsFrom(d), isTrue);
    expect(d.withDose(0, _reps(3)).differsFrom(d), isTrue);
  });

  test("a preset's copy is a new routine of the user's own (RO-3)", () {
    final preset = Routine(
      name: 'Upper body',
      isPreset: true,
      steps: [RoutineStep(exerciseId: 'a', dose: _reps())],
    );
    expect(() => RoutineDraft.of(preset), throwsArgumentError);
    final d = RoutineDraft.copyOf('upper_body', preset);
    expect(d.presetId, 'upper_body');
    // Shown under the preset's name; saved as a copy.
    expect(d.name, 'Upper body');
    final r = d.toRoutine();
    expect(r.name, 'Upper body (copy)');
    expect(r.id, 0);
    expect(r.isPreset, isFalse);
    expect(r.steps, preset.steps);
    // A name the user typed is kept.
    expect(d.withName('Mine').toRoutine().name, 'Mine');
    // Changing only a dose still saves a copy, never the preset.
    final changed = d.withDose(0, _reps(3));
    expect(changed.differsFrom(d), isTrue);
    expect(changed.toRoutine().name, 'Upper body (copy)');
    expect(changed.toRoutine().isPreset, isFalse);
  });

  test('copyName gives "(copy 2)", "(copy 3)" when the earlier names are '
      'taken (D62)', () {
    expect(RoutineDraft.copyName('Upper body'), 'Upper body (copy)');
    expect(
      RoutineDraft.copyName('Upper body', taken: ['Upper body (copy)']),
      'Upper body (copy 2)',
    );
    expect(
      RoutineDraft.copyName(
        'Upper body',
        taken: [' Upper body (copy) ', 'Upper body (copy 2)', 'Other'],
      ),
      'Upper body (copy 3)',
    );
    // A gap is filled first.
    expect(
      RoutineDraft.copyName('Upper body', taken: ['Upper body (copy 2)']),
      'Upper body (copy)',
    );
  });

  test('toRoutine names a preset copy apart from takenNames, and leaves a '
      'changed name alone (D62)', () {
    final preset = Routine(
      name: 'Upper body',
      isPreset: true,
      steps: [RoutineStep(exerciseId: 'a', dose: _reps())],
    );
    final d = RoutineDraft.copyOf('upper_body', preset);
    expect(
      d.toRoutine(takenNames: ['Upper body (copy)']).name,
      'Upper body (copy 2)',
    );
    expect(d.withName('Mine').toRoutine(takenNames: ['Mine']).name, 'Mine');
  });

  test('a numbered copy name also stays within the name limit', () {
    final long = 'y' * Routine.maxNameLength;
    final first = RoutineDraft.copyName(long);
    final second = RoutineDraft.copyName(long, taken: [first]);
    expect(second.endsWith(' (copy 2)'), isTrue);
    expect(second.runes.length, Routine.maxNameLength);
    expect(second, isNot(first));
  });

  test('copyName stays within the name limit', () {
    final long = 'y' * Routine.maxNameLength;
    final name = RoutineDraft.copyName(long);
    expect(name.endsWith(' (copy)'), isTrue);
    expect(name.runes.length, Routine.maxNameLength);
  });
}
