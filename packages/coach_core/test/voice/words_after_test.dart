import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

void main() {
  group('wordsAfter: what was heard since the app last forgot (D58)', () {
    test('nothing forgotten passes every word on', () {
      expect(wordsAfter("I'm ready", ''), 'im ready');
    });

    test('the forgotten words are left out', () {
      expect(wordsAfter("one two I'm ready", 'one two'), 'im ready');
    });

    test('words are compared as the matcher reads them', () {
      expect(wordsAfter('Start, pause', 'start'), 'pause');
      expect(wordsAfter("Let's go", 'Lets go'), '');
      expect(wordsAfter('I’m ready', "I'm ready"), '');
    });

    test('whole words, not letters: "go ahead" after "go" is kept', () {
      expect(wordsAfter('go ahead', 'go'), 'ahead');
      expect(wordsAfter('going ahead', 'go'), 'going ahead');
    });

    test('nothing new gives nothing', () {
      expect(wordsAfter('one two', 'one two'), '');
      expect(wordsAfter('one two', 'one two three'), '');
    });

    test('words that start afresh after a gap in speech are all new', () {
      expect(wordsAfter('Pause', "I'm ready"), 'pause');
      expect(wordsAfter('take a break', 'one two three'), 'take a break');
    });

    test('earlier words rewritten by the recognizer: as many words are '
        'skipped as were forgotten', () {
      expect(
        wordsAfter('Five 78 910 done pause', 'Five 678 910 done'),
        'pause',
      );
      expect(wordsAfter('Five 78 910', 'Five 678 910 done'), '');
    });

    test("a rewritten echo of the app's own voice is not passed on whole", () {
      final heard = wordsAfter(
        'Get into position I will start when I can see you',
        'Kit into position I will start',
      );
      expect(heard, 'when i can see you');
      expect(matchVoiceCommand(heard), isNull);
    });

    test('the same words said again with nothing in between are dropped '
        '(read as a rewrite)', () {
      expect(wordsAfter("I'm ready", "I'm ready"), '');
      expect(wordsAfter('add 60 seconds', 'add 30 seconds'), '');
    });
  });
}
