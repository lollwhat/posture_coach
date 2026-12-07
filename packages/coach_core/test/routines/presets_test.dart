import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import '../coaching/shipped_exercises.dart';
import '../content/content_support.dart';

Map<String, Object?> _step(String id, [Map<String, Object?>? dose]) => {
  'exercise': id,
  'dose': dose ?? {'sets': 2, 'reps': 10, 'restSeconds': 30},
};

Map<String, Object?> _preset(String id, List<Map<String, Object?>> steps) => {
  'id': id,
  'name': 'Name of $id',
  'steps': steps,
};

Map<String, Object?> _file(List<Map<String, Object?>> presets) => {
  'version': '0.1.0',
  'status': 'provisional',
  'presets': presets,
};

/// Preset routines (RO-3).
void main() {
  Map<String, Object?> shippedHome() =>
      jsonDecode(File('$programmeAssetDir/home.json').readAsStringSync())
          as Map<String, Object?>;

  Future<HomeContent> content(Map<String, Object?> home) async => HomeContent(
    home: HomeCatalogue.fromJson(home),
    catalogue: ExerciseCatalogue.parse(shippedCatalogueSource()),
    exercises: await loadShipped(),
  );

  group('parsing', () {
    test('reads ids, names, steps and doses in order', () {
      final c = PresetCatalogue.parse(
        jsonEncode(
          _file([
            _preset('both', [
              _step('wall_slide'),
              _step('split_squat', {'sets': 3, 'reps': 8, 'restSeconds': 45}),
            ]),
            _preset('one', [_step('wall_slide')]),
          ]),
        ),
      );
      expect(c.version, '0.1.0');
      expect(c.isPlaceholder, isFalse);
      expect([for (final p in c.presets) p.id], ['both', 'one']);
      final r = c.presets.first.routine;
      expect(r.name, 'Name of both');
      expect(r.isPreset, isTrue);
      expect(r.id, 0);
      expect(r.steps, [
        RoutineStep(
          exerciseId: 'wall_slide',
          dose: Dose(sets: 2, reps: 10, restSeconds: 30),
        ),
        RoutineStep(
          exerciseId: 'split_squat',
          dose: Dose(sets: 3, reps: 8, restSeconds: 45),
        ),
      ]);
    });

    test('placeholder status is reported (D19)', () {
      final json = _file([
        _preset('p', [_step('wall_slide')]),
      ])..['status'] = 'placeholder';
      expect(PresetCatalogue.fromJson(json).isPlaceholder, isTrue);
    });

    test('malformed files are a FormatException', () {
      final bad = <String, Map<String, Object?>>{
        'not JSON': {},
        'repeated id': _file([
          _preset('p', [_step('wall_slide')]),
          _preset('p', [_step('split_squat')]),
        ]),
        'bad id': _file([
          _preset('Bad-Id', [_step('wall_slide')]),
        ]),
        'no steps': _file([_preset('p', [])]),
        '13 steps': _file([
          _preset('p', List.generate(13, (_) => _step('wall_slide'))),
        ]),
        'dose over the limits': _file([
          _preset('p', [
            _step('wall_slide', {'sets': 6, 'reps': 10, 'restSeconds': 30}),
          ]),
        ]),
        'empty exercise': _file([
          _preset('p', [_step('')]),
        ]),
        'empty version': _file([])..['version'] = ' ',
        'unknown status': _file([])..['status'] = 'final',
        'name too long': _file([
          {
            ..._preset('p', [_step('wall_slide')]),
            'name': 'x' * 41,
          },
        ]),
      };
      for (final MapEntry(:key, :value) in bad.entries) {
        final source = key == 'not JSON' ? '{' : jsonEncode(value);
        expect(
          () => PresetCatalogue.parse(source),
          throwsFormatException,
          reason: key,
        );
      }
    });
  });

  group('available (RO-3)', () {
    test('every preset whose exercises ship is shown, in order', () async {
      final c = PresetCatalogue.fromJson(
        _file([
          _preset('a', [_step('wall_slide')]),
          _preset('b', [_step('split_squat'), _step('wall_slide')]),
        ]),
      );
      expect(
        [for (final p in c.available(await content(shippedHome()))) p.id],
        ['a', 'b'],
      );
    });

    test('a preset with an unknown exercise is left out', () async {
      final c = PresetCatalogue.fromJson(
        _file([
          _preset('ok', [_step('wall_slide')]),
          _preset('unknown', [_step('wall_slide'), _step('push_up')]),
        ]),
      );
      expect(
        [for (final p in c.available(await content(shippedHome()))) p.id],
        ['ok'],
      );
    });

    test('a preset with an exercise the home content does not offer (gated) '
        'is left out', () async {
      final home = shippedHome();
      // split_squat stays in the exercise catalogue and has a coaching
      // file, but is no longer on the home catalogue.
      (home['bodyParts']! as List).removeWhere(
        (p) => (p as Map)['id'] == 'hips_legs',
      );
      final c = PresetCatalogue.fromJson(
        _file([
          _preset('ok', [_step('wall_slide')]),
          _preset('gated', [_step('split_squat')]),
        ]),
      );
      expect([for (final p in c.available(await content(home))) p.id], ['ok']);
    });

    test('a hold dose for a rep exercise is left out', () async {
      final c = PresetCatalogue.fromJson(
        _file([
          _preset('ok', [_step('wall_slide')]),
          _preset('hold', [
            _step('wall_slide', {
              'sets': 1,
              'holdSeconds': 20,
              'restSeconds': 30,
            }),
          ]),
        ]),
      );
      expect(
        [for (final p in c.available(await content(shippedHome()))) p.id],
        ['ok'],
      );
    });
  });
}
