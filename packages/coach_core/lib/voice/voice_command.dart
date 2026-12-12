/// Voice commands during a routine run (D58): what the user said, turned
/// into one of a few commands by fixed phrase rules. The speech recognizer
/// (an OS service in the app) only turns sound into words; this file decides
/// what the words mean, so it is rule-based and testable without a device.
library;

import '../routines/dose.dart';

/// A command the user can say during a run (D58).
sealed class VoiceCommand {
  const VoiceCommand();
}

/// "I'm ready", "let's go", "continue": start what is waiting now (the set,
/// the next set during rest, the next exercise), or resume after a pause.
final class ReadyCommand extends VoiceCommand {
  const ReadyCommand();

  @override
  bool operator ==(Object other) => other is ReadyCommand;

  @override
  int get hashCode => (ReadyCommand).hashCode;

  @override
  String toString() => 'ReadyCommand()';
}

/// "Pause", "pause for a bit", "take a break": pause the run.
final class PauseCommand extends VoiceCommand {
  const PauseCommand();

  @override
  bool operator ==(Object other) => other is PauseCommand;

  @override
  int get hashCode => (PauseCommand).hashCode;

  @override
  String toString() => 'PauseCommand()';
}

/// "Add 30 seconds", "another minute", "more rest": add [seconds] to the
/// rest countdown now running.
final class AddRestCommand extends VoiceCommand {
  const AddRestCommand(this.seconds)
    : assert(
        seconds >= minSeconds && seconds <= maxSeconds,
        'seconds out of range',
      );

  final int seconds;

  /// What "more rest" adds when no time is said. A developer's choice for
  /// the interface, not clinical advice: half a minute, matching the
  /// catalogue's default rest between sets.
  static const defaultSeconds = 30;

  /// The most one command adds: D52's longest rest. A larger number said
  /// is cut to this.
  static const maxSeconds = DoseLimits.maxRestSeconds;

  /// The least one command adds.
  static const minSeconds = 1;

  @override
  bool operator ==(Object other) =>
      other is AddRestCommand && other.seconds == seconds;

  @override
  int get hashCode => Object.hash(AddRestCommand, seconds);

  @override
  String toString() => 'AddRestCommand($seconds)';
}

/// The command in [transcript], or `null` when it holds none.
///
/// Pause and add-rest match whole words and honor nearby negation.
/// Starting or resuming requires an affirmative phrase, since the recognizer
/// can report incomplete speech without punctuation. When several commands
/// are in the text, the first one said wins. The app forgets what it heard
/// after acting ([wordsAfter]).
VoiceCommand? matchVoiceCommand(String transcript) {
  final words = _words(transcript);
  if (words.isEmpty) return null;
  _Match? best;
  void consider(_Match? m) {
    if (m != null && (best == null || m.start < best!.start)) best = m;
  }

  consider(_findAddRest(words));
  for (final phrase in _pausePhrases) {
    consider(_findPhrase(words, phrase, const PauseCommand()));
  }
  if (_isReady(transcript, words, before: best?.start)) {
    return const ReadyCommand();
  }
  return best?.command;
}

class _Match {
  const _Match(this.start, this.command);
  final int start;
  final VoiceCommand command;
}

/// The words of [transcript], what the speech recognizer has heard so
/// far, that came after [forgotten], what it had heard when the app last
/// forgot (after a command, and after the app has spoken, so its own voice
/// is not taken as a command, D58). Words are compared as
/// [matchVoiceCommand] normalizes them, case and punctuation ignored, and
/// come back in that form.
///
/// - [transcript] goes on from [forgotten]: only the words after it.
/// - No word in the same place as in [forgotten]: iOS starts its words
///   afresh after a gap in speech ("I'm ready" is followed by "Pause", not
///   "I'm ready pause"), so all of [transcript] is new.
/// - Otherwise the recognizer rewrote earlier words ("Five 678" becoming
///   "Five 78", "Kit into position" becoming "Get into position"): as many
///   words are skipped as [forgotten] had.
///
/// So the same words said again with nothing heard in between ("add 30
/// seconds", then "add 60 seconds") read as a rewrite and are dropped. In
/// a run the app replies to every command it acts on, and that reply moves
/// [forgotten] on.
String wordsAfter(String transcript, String forgotten) {
  final all = _words(transcript);
  final skip = _words(forgotten);
  if (skip.isEmpty) return all.join(' ');
  var same = 0;
  for (var i = 0; i < all.length && i < skip.length; i++) {
    if (all[i] == skip[i]) same++;
  }
  if (same == 0) return all.join(' ');
  return all.skip(skip.length).join(' ');
}

/// Lower case words, apostrophes dropped ("I'm" is "im"), any other
/// character that is not a letter or digit a word break.
List<String> _words(String text) => text
    .toLowerCase()
    .replaceAll(RegExp("['’]"), '')
    .split(RegExp(r'[^a-z0-9]+'))
    .where((w) => w.isNotEmpty)
    .toList();

const _negations = {
  'not',
  'dont',
  'never',
  'cant',
  'isnt',
  'arent',
  'aint',
  'wont',
  // "I'm getting ready" is not ready yet.
  'getting',
};

/// A negation (or "getting") in the three words before [index], so "I
/// don't want to start" is caught too.
bool _negated(List<String> words, int index) {
  for (var i = index - 1; i >= 0 && i >= index - 3; i--) {
    if (_negations.contains(words[i])) return true;
  }
  return false;
}

const _pausePhrases = [
  ['pause'],
  ['take', 'a', 'break'],
  ['take', 'a', 'breather'],
  ['hold', 'on'],
  ['hang', 'on'],
  ['give', 'me', 'a', 'sec'],
  ['give', 'me', 'a', 'second'],
  ['give', 'me', 'a', 'moment'],
  ['one', 'moment'],
];

// An affirmative statement or instruction with common acknowledgments,
// immediate timing and polite phrasing. Match the whole utterance so that
// "not quite ready to start" cannot fall through to the word "start".
const _readyLeadIn = r'(?:(?:ok|okay|yes|yeah|alright|all right|please|now) )*';
const _readyPhrase =
    r'(?:(?:(?:im|i am) )?ready(?: to (?:start|begin|continue|resume|go|carry on))?'
    r'|(?:i can )?(?:continue|resume)|carry on|go ahead|lets go'
    r'|(?:lets )?(?:start|begin)(?: (?:the|this) (?:next )?(?:set|exercise|routine))?)';
final _readyUtterance = RegExp(
  '^(?:$_readyLeadIn$_readyPhrase )*$_readyLeadIn$_readyPhrase'
  r'(?: (?:now|please))*$',
);
final _nextCommandLink = RegExp(r' (?:and then|then|and|no wait)$');
final _newReadyStatement = RegExp(
  r"(?:[!?;]|[^.]\.|\b(?:it|that|yet),)\s*(?=i(?:['’]?m|\s+am)\b)",
  caseSensitive: false,
);

bool _isReady(String transcript, List<String> words, {required int? before}) {
  // If the recognizer reports several commands together, a clear ready
  // phrase can still win before the first pause or add-rest command.
  final end = before ?? words.length;
  var start = 0;
  var statementOffset = 0;
  // Allow an explicit "I'm ready" after a sentence or a completed clause
  // such as "I don't want that,". A comma or ellipsis within "I don't
  // think I'm ready" can be a hesitation, so keep the preceding context.
  for (final boundary in _newReadyStatement.allMatches(transcript)) {
    final index = _words(transcript.substring(0, boundary.end)).length;
    if (index >= end) break;
    start = index;
    statementOffset = boundary.end;
  }
  final question = transcript.indexOf('?', statementOffset);
  if (question >= 0 &&
      _words(transcript.substring(0, question)).length <= end) {
    return false;
  }
  var utterance = words.getRange(start, end).join(' ');
  if (before != null) utterance = utterance.replaceFirst(_nextCommandLink, '');
  return _readyUtterance.hasMatch(utterance);
}

_Match? _findPhrase(
  List<String> words,
  List<String> phrase,
  VoiceCommand command,
) {
  outer:
  for (var i = 0; i + phrase.length <= words.length; i++) {
    for (var j = 0; j < phrase.length; j++) {
      if (words[i + j] != phrase[j]) continue outer;
    }
    if (_negated(words, i)) continue;
    return _Match(i, command);
  }
  return null;
}

/// Words that ask for more time.
const _moreWords = {'add', 'more', 'extra', 'another', 'extend'};

/// Words that name rest time.
const _timeWords = {
  'rest',
  'time',
  'second',
  'seconds',
  'sec',
  'secs',
  'minute',
  'minutes',
  'min',
  'mins',
};

/// "15s" or "15sec", as a recognizer may write a time.
bool _secondsShort(String word) => RegExp(r'^\d+(s|sec|secs)$').hasMatch(word);

const _minuteWords = {'minute', 'minutes', 'min', 'mins'};

const _secondWords = {'second', 'seconds', 'sec', 'secs'};

/// A number said without "seconds" or "minutes" counts as seconds only from
/// this size up, so "one more time" is not one second.
const _smallestBareSeconds = 5;

/// "Add 30 seconds", "30 more seconds", "another minute", "more rest",
/// "extend the rest": a more-word and a time-word within four words of
/// each other. The time said is read from the words around them.
_Match? _findAddRest(List<String> words) {
  for (var i = 0; i < words.length; i++) {
    if (!_moreWords.contains(words[i]) || _negated(words, i)) continue;
    final from = (i - 4).clamp(0, words.length);
    final to = (i + 5).clamp(0, words.length);
    final window = words.sublist(from, to);
    final timeAt = window.indexWhere(
      (w) => _timeWords.contains(w) || _secondsShort(w),
    );
    if (timeAt < 0) continue;
    // Said where its first word is: the more-word, or a number or time
    // before it ("30 more seconds").
    var start = i;
    for (var j = from; j < i; j++) {
      if (_number(words, j) != null || _timeWords.contains(words[j])) {
        start = j;
        break;
      }
    }
    return _Match(start, AddRestCommand(_seconds(window)));
  }
  return null;
}

/// The time said in [window], in seconds: a number followed by a minute
/// word is minutes, any other number seconds (a bare number under five is
/// ignored); "a minute" or "another
/// minute" with no number is one minute; "half a minute" is 30 s; nothing
/// said is [AddRestCommand.defaultSeconds]. Cut to the command's range.
int _seconds(List<String> window) {
  int? value;
  var minutes = false;
  for (var i = 0; i < window.length; i++) {
    final parsed = _number(window, i);
    if (parsed == null) continue;
    final next = i + parsed.length;
    final unit = next < window.length ? window[next] : null;
    final isMinutes = _minuteWords.contains(unit);
    final hasUnit =
        isMinutes || _secondWords.contains(unit) || _secondsShort(window[i]);
    // A bare small number is not a time: "one more time".
    if (!hasUnit && parsed.value < _smallestBareSeconds) continue;
    value = parsed.value;
    minutes = isMinutes;
    break;
  }
  if (value == null) {
    final half = _containsSequence(window, const ['half', 'a', 'minute']);
    if (half) return 30;
    if (window.any(_minuteWords.contains)) {
      value = 1;
      minutes = true;
    } else {
      return AddRestCommand.defaultSeconds;
    }
  }
  final seconds = minutes ? value * 60 : value;
  return seconds.clamp(AddRestCommand.minSeconds, AddRestCommand.maxSeconds);
}

bool _containsSequence(List<String> words, List<String> sequence) {
  outer:
  for (var i = 0; i + sequence.length <= words.length; i++) {
    for (var j = 0; j < sequence.length; j++) {
      if (words[i + j] != sequence[j]) continue outer;
    }
    return true;
  }
  return false;
}

const _units = {
  'zero': 0,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'thirteen': 13,
  'fourteen': 14,
  'fifteen': 15,
  'sixteen': 16,
  'seventeen': 17,
  'eighteen': 18,
  'nineteen': 19,
};

const _tens = {
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fifty': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
};

/// A number starting at [i]: digits ("30", or "30s" as the recognizer may
/// write it), or number words up to ninety-nine ("forty five").
({int value, int length})? _number(List<String> words, int i) {
  final digits = RegExp(r'^(\d+)(s|sec|secs)?$').firstMatch(words[i]);
  if (digits != null) {
    return (value: int.parse(digits.group(1)!), length: 1);
  }
  final word = words[i];
  if (_units[word] case final unit?) return (value: unit, length: 1);
  if (_tens[word] case final ten?) {
    if (i + 1 < words.length) {
      final unit = _units[words[i + 1]];
      if (unit != null && unit > 0 && unit < 10) {
        return (value: ten + unit, length: 2);
      }
    }
    return (value: ten, length: 1);
  }
  return null;
}
