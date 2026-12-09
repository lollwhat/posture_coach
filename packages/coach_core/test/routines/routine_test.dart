import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import '../content/content_support.dart';

final _dose = Dose(sets: 2, reps: 10, restSeconds: 30);

RoutineStep _step(String id) => RoutineStep(exerciseId: id, dose: _dose);

Routine _routine({String name = 'Morning', int steps = 1, int id = 0}) =>
    Routine(id: id, name: name, steps: List.generate(steps, (_) => _step('a')));

/// The routine model (D51, RO-2).
void main() {
  group('Routine validation', () {
    test('the name is trimmed and 1–40 characters', () {
      expect(_routine(name: '  Morning  ').name, 'Morning');
      expect(_routine(name: 'x').name, 'x');
      expect(_routine(name: 'x' * 40).name, hasLength(40));
      expect(_routine(name: '  ${'x' * 40}  ').name, hasLength(40));
      expect(() => _routine(name: ''), throwsArgumentError);
      expect(() => _routine(name: '   '), throwsArgumentError);
      expect(() => _routine(name: 'x' * 41), throwsArgumentError);
    });

    test('a character outside the basic plane counts as one', () {
      expect(_routine(name: '💪' * 40).name.runes, hasLength(40));
      expect(() => _routine(name: '💪' * 41), throwsArgumentError);
    });

    test('has 1–12 steps', () {
      expect(_routine(steps: 1).steps, hasLength(1));
      expect(_routine(steps: 12).steps, hasLength(12));
      expect(() => _routine(steps: 0), throwsArgumentError);
      expect(() => _routine(steps: 13), throwsArgumentError);
    });

    test('the same exercise may appear twice', () {
      final r = Routine(
        name: 'Twice',
        steps: [_step('wall_slide'), _step('split_squat'), _step('wall_slide')],
      );
      expect(
        [for (final s in r.steps) s.exerciseId],
        ['wall_slide', 'split_squat', 'wall_slide'],
      );
    });

    test('id is 0 until stored and never negative', () {
      expect(_routine().id, 0);
      expect(_routine(id: 7).id, 7);
      expect(() => _routine(id: -1), throwsArgumentError);
    });

    test('steps are unmodifiable', () {
      expect(() => _routine().steps.add(_step('b')), throwsUnsupportedError);
    });

    test('a step needs an exercise id', () {
      expect(
        () => RoutineStep(exerciseId: '', dose: _dose),
        throwsArgumentError,
      );
    });

    test('copyWith keeps the preset flag and checks the name', () {
      final r = Routine(name: 'P', isPreset: true, steps: [_step('a')]);
      final c = r.copyWith(id: 3, name: ' Q ');
      expect((c.id, c.name, c.isPreset), (3, 'Q', true));
      expect(c.steps, r.steps);
      expect(() => r.copyWith(name: ''), throwsArgumentError);
    });
  });

  group('Routine.single (RO-1)', () {
    test('is a one-step routine named after the exercise', () {
      final catalogue = ExerciseCatalogue.parse(shippedCatalogueSource());
      final ws = catalogue.exercises['wall_slide']!;
      final r = Routine.single(ws, _dose);
      expect(r.name, 'Wall slide');
      expect(r.isPreset, isFalse);
      expect(r.id, 0);
      expect(r.steps, [RoutineStep(exerciseId: 'wall_slide', dose: _dose)]);
    });
  });

  group('viewChanges', () {
    const views = {
      'f1': CameraView.front,
      'f2': CameraView.front,
      's1': CameraView.side,
      's2': CameraView.side,
    };
    List<int> changes(List<String> ids) => viewChanges(
      Routine(name: 'r', steps: [for (final id in ids) _step(id)]),
      (id) => views[id]!,
    );

    test('one step has no change', () {
      expect(changes(['f1']), isEmpty);
      expect(changes(['s1']), isEmpty);
    });

    test('the same view throughout has no change', () {
      expect(changes(['f1', 'f2', 'f1']), isEmpty);
      expect(changes(['s1', 's2']), isEmpty);
    });

    test('each step whose view differs from the one before', () {
      expect(changes(['f1', 's1']), [1]);
      expect(changes(['s1', 'f1']), [1]);
      expect(changes(['f1', 'f2', 's1', 's2', 'f1']), [2, 4]);
      expect(changes(['f1', 's1', 'f1', 's1']), [1, 2, 3]);
    });

    test('stepViewChanges takes a list of steps, empty included', () {
      expect(stepViewChanges([], (id) => views[id]!), isEmpty);
      expect(
        stepViewChanges([
          _step('f1'),
          _step('s1'),
          _step('s2'),
        ], (id) => views[id]!),
        [1],
      );
    });
  });
}
