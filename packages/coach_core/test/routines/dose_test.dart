import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import '../content/content_support.dart';

Dose _reps({int sets = 1, int reps = 10, int rest = 30}) =>
    Dose(sets: sets, reps: reps, restSeconds: rest);

Dose _hold({int sets = 1, int hold = 20, int rest = 30}) =>
    Dose(sets: sets, holdSeconds: hold, restSeconds: rest);

/// The dose and its input limits (D52).
void main() {
  group('DoseLimits holds the D52 numbers', () {
    test('sets 1–5, reps 1–30, hold 5–60 s, rest 0–180 s in 15 s steps', () {
      expect((DoseLimits.minSets, DoseLimits.maxSets), (1, 5));
      expect((DoseLimits.minReps, DoseLimits.maxReps), (1, 30));
      expect((DoseLimits.minHoldSeconds, DoseLimits.maxHoldSeconds), (5, 60));
      expect((DoseLimits.minRestSeconds, DoseLimits.maxRestSeconds), (0, 180));
      expect(DoseLimits.restStepSeconds, 15);
    });
  });

  group('Dose limits at each edge, both sides', () {
    test('sets', () {
      expect(_reps(sets: 1).sets, 1);
      expect(_reps(sets: 5).sets, 5);
      expect(() => _reps(sets: 0), throwsArgumentError);
      expect(() => _reps(sets: 6), throwsArgumentError);
    });

    test('reps', () {
      expect(_reps(reps: 1).reps, 1);
      expect(_reps(reps: 30).reps, 30);
      expect(() => _reps(reps: 0), throwsArgumentError);
      expect(() => _reps(reps: 31), throwsArgumentError);
    });

    test('hold', () {
      expect(_hold(hold: 5).holdSeconds, 5);
      expect(_hold(hold: 60).holdSeconds, 60);
      expect(() => _hold(hold: 4), throwsArgumentError);
      expect(() => _hold(hold: 61), throwsArgumentError);
    });

    test('rest', () {
      expect(_reps(rest: 0).restSeconds, 0);
      expect(_reps(rest: 180).restSeconds, 180);
      expect(() => _reps(rest: -15), throwsArgumentError);
      expect(() => _reps(rest: 195), throwsArgumentError);
    });

    test('rest only in 15 s steps', () {
      for (var r = 0; r <= 180; r += 15) {
        expect(_reps(rest: r).restSeconds, r);
      }
      expect(() => _reps(rest: 1), throwsArgumentError);
      expect(() => _reps(rest: 14), throwsArgumentError);
      expect(() => _reps(rest: 16), throwsArgumentError);
      expect(() => _reps(rest: 179), throwsArgumentError);
    });

    test('the allowed checks agree with the constructor', () {
      expect(DoseLimits.setsAllowed(0), isFalse);
      expect(DoseLimits.setsAllowed(5), isTrue);
      expect(DoseLimits.repsAllowed(31), isFalse);
      expect(DoseLimits.holdAllowed(5), isTrue);
      expect(DoseLimits.restAllowed(45), isTrue);
      expect(DoseLimits.restAllowed(50), isFalse);
    });
  });

  group('Dose', () {
    test('needs reps or a hold, never both', () {
      expect(() => Dose(sets: 1, restSeconds: 30), throwsArgumentError);
      expect(
        () => Dose(sets: 1, reps: 10, holdSeconds: 20, restSeconds: 30),
        throwsArgumentError,
      );
      expect(_reps().isHold, isFalse);
      expect(_hold().isHold, isTrue);
    });

    test('copyWith keeps the kind and checks limits', () {
      final d = _reps().copyWith(sets: 3, reps: 12, holdSeconds: 20);
      expect(d, _reps(sets: 3, reps: 12));
      expect(_hold().copyWith(holdSeconds: 30), _hold(hold: 30));
      expect(() => _reps().copyWith(sets: 6), throwsArgumentError);
    });

    test('JSON round trip', () {
      for (final d in [_reps(sets: 3, reps: 12, rest: 45), _hold(hold: 60)]) {
        expect(Dose.fromJson(d.toJson()), d);
      }
    });

    test('JSON outside the limits or malformed is a FormatException', () {
      for (final json in [
        {'sets': 6, 'reps': 10, 'restSeconds': 30},
        {'sets': 1, 'reps': 10, 'restSeconds': 20},
        {'sets': 1, 'restSeconds': 30},
        {'sets': '1', 'reps': 10, 'restSeconds': 30},
        {'sets': 1, 'reps': 10},
      ]) {
        expect(
          () => Dose.fromJson(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });
  });

  group('catalogue default (D52)', () {
    final catalogue = ExerciseCatalogue.parse(shippedCatalogueSource());

    test('sets default to 1 when the catalogue gives none', () {
      final ws = catalogue.exercises['wall_slide']!;
      expect(ws.dosage.sets, 1);
      expect(
        Dose.defaultFor(ws, catalogue.timing),
        Dose(sets: 1, reps: 10, restSeconds: 30),
      );
    });

    test('an optional "sets" in the catalogue is read', () {
      final json = shippedCatalogueJson();
      ((json['exercises']! as List).first as Map)['dosage'] = {
        'sets': 3,
        'holdSeconds': 20,
      };
      final c = ExerciseCatalogue.fromJson(json);
      expect(
        Dose.defaultFor(c.exercises['wall_slide']!, c.timing),
        Dose(sets: 3, holdSeconds: 20, restSeconds: 30),
      );
    });

    test('"sets" of 0 in the catalogue is rejected', () {
      final json = shippedCatalogueJson();
      ((json['exercises']! as List).first as Map)['dosage'] = {
        'sets': 0,
        'reps': 10,
      };
      expect(() => ExerciseCatalogue.fromJson(json), throwsFormatException);
    });

    test('every shipped exercise default is within the limits', () {
      for (final e in catalogue.exercises.values) {
        expect(
          () => Dose.defaultFor(e, catalogue.timing),
          returnsNormally,
          reason: e.id,
        );
      }
    });

    test('a default outside the limits throws', () {
      final json = shippedCatalogueJson();
      ((json['exercises']! as List).first as Map)['dosage'] = {'reps': 40};
      final c = ExerciseCatalogue.fromJson(json);
      expect(
        () => Dose.defaultFor(c.exercises['wall_slide']!, c.timing),
        throwsArgumentError,
      );
    });
  });
}
