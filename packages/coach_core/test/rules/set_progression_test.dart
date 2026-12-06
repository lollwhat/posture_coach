import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

void main() {
  group('SetLevel', () {
    test('starts at 1 set with no answered offer (RE-6)', () {
      final level = SetLevel();
      expect(level.sets, 1);
      expect(level.offerAnsweredAfter, isNull);
      expect(SetProgression.startingSets, 1);
      expect(SetProgression.maxSets, 2);
    });

    test('rejects set counts outside 1 to 2 (v1 cap, D30)', () {
      expect(() => SetLevel(sets: 0), throwsArgumentError);
      expect(() => SetLevel(sets: 3), throwsArgumentError);
      expect(SetLevel(sets: 2).sets, 2);
    });
  });

  group('FeelRating', () {
    test('round-trips its stored name and rejects others', () {
      for (final r in FeelRating.values) {
        expect(FeelRating.fromName(r.name), r);
      }
      expect(() => FeelRating.fromName('fine'), throwsFormatException);
    });
  });
}
