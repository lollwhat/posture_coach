import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

void main() {
  group('matchVoiceCommand (D58)', () {
    group('ready', () {
      for (final said in [
        "I'm ready",
        'im ready',
        'Ready!',
        'ok ready',
        "let's go",
        'lets go',
        'continue',
        'I can continue',
        'carry on',
        'resume',
        'start',
        'go ahead',
        'begin',
      ]) {
        test('"$said"', () {
          expect(matchVoiceCommand(said), const ReadyCommand());
        });
      }
    });

    group('pause', () {
      for (final said in [
        'pause',
        'Pause for a bit.',
        'can you pause',
        'take a break',
        "I'll take a breather",
        'hold on',
        'hang on a second',
        'give me a sec',
        'give me a moment',
        'one moment',
      ]) {
        test('"$said"', () {
          expect(matchVoiceCommand(said), const PauseCommand());
        });
      }
    });

    group('add rest', () {
      final cases = {
        'add 30 seconds': 30,
        'add 30 more seconds on the rest timer': 30,
        '30 more seconds': 30,
        'add thirty seconds': 30,
        'add forty five seconds': 45,
        'fifteen more seconds please': 15,
        'add 15s': 15,
        'another minute': 60,
        'add a minute': 60,
        'add one more minute': 60,
        'add two minutes': 120,
        'add half a minute': 30,
        'more rest': 30,
        'extend the rest': 30,
        'I need more time': 30,
        'extra 20 seconds': 20,
        'add 10 minutes': 180, // cut to the most one command adds
        'one more time please': 30, // "one" with no unit is not a time
      };
      cases.forEach((said, seconds) {
        test('"$said" adds $seconds s', () {
          expect(matchVoiceCommand(said), AddRestCommand(seconds));
        });
      });
    });

    group('no command', () {
      for (final said in [
        '',
        '   ',
        'already',
        'that was hard',
        'restart',
        'upstart',
        'paused',
        'continued',
        'one two three',
        'more',
        'seconds',
      ]) {
        test('"$said"', () {
          expect(matchVoiceCommand(said), isNull);
        });
      }
    });

    group('negated words are ignored', () {
      for (final said in [
        "I'm not ready",
        "I'm not ready yet",
        "don't pause",
        "can't continue",
        "don't start",
        "I don't need more time",
        "I'm getting ready",
        "I don't want to start yet",
        "I don't want to pause",
      ]) {
        test('"$said"', () {
          expect(matchVoiceCommand(said), isNull);
        });
      }
    });

    test('a negation further back does not cancel a later command', () {
      expect(
        matchVoiceCommand("no I don't want that, I'm ready"),
        const ReadyCommand(),
      );
    });

    test('the first command said wins', () {
      expect(matchVoiceCommand('pause, then ready'), const PauseCommand());
      expect(matchVoiceCommand('ready, no wait, pause'), const ReadyCommand());
      expect(
        matchVoiceCommand('add 30 seconds then start'),
        const AddRestCommand(30),
      );
      // An "add" said after another command is later, even though its
      // time words reach back.
      expect(
        matchVoiceCommand("I'm ready, add 30 seconds"),
        const ReadyCommand(),
      );
      expect(matchVoiceCommand('pause, more rest'), const PauseCommand());
      expect(
        matchVoiceCommand('thirty more seconds, then ready'),
        const AddRestCommand(30),
      );
    });

    test('case and curly apostrophes are ignored', () {
      expect(matchVoiceCommand('I’M READY'), const ReadyCommand());
      expect(matchVoiceCommand('LET’S GO'), const ReadyCommand());
    });
  });

  group('AddRestCommand', () {
    test('value equality', () {
      expect(const AddRestCommand(30), const AddRestCommand(30));
      expect(const AddRestCommand(30), isNot(const AddRestCommand(60)));
    });

    test('its most is the longest rest a dose allows (D52)', () {
      expect(AddRestCommand.maxSeconds, DoseLimits.maxRestSeconds);
    });
  });
}
