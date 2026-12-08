import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

void main() {
  group('FeelRating', () {
    test('round-trips its stored name and rejects others', () {
      for (final r in FeelRating.values) {
        expect(FeelRating.fromName(r.name), r);
      }
      expect(() => FeelRating.fromName('fine'), throwsFormatException);
    });
  });
}
