/// Copy guard: no screen, cue or content claims a diagnosis, cause or cure
/// (NF-6, CLAUDE.md hard rule).
///
/// Scans the user-facing strings in `assets/exercises/` and
/// `assets/programme/`, and the string literals in `lib/`. It is a tripwire
/// for wording, not a substitute for the copy review before each release: it
/// cannot judge tone or implication, only the phrases below.
///
/// Not scanned:
/// - JSON `source` and `notes` values. They are developer notes and must
///   never hold user-facing copy; add a new key for user-facing notes.
/// - `assets/recording_scripts/`: shown only in the build-flag recording
///   mode (D10), to the developer.
///
/// Red-flag items are expected as questions ending in `?` ("Have you been
/// diagnosed with …?"). A statement form ("Previous diagnosis of …") fails
/// this guard on purpose: rephrase it as a question.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A banned phrase and whether a nearby negation or a question excuses it.
class _Rule {
  const _Rule(this.name, this.pattern, {this.excused = true});
  final String name;
  final RegExp pattern;

  /// Disclaimers ("This is not a diagnosis") and questions ("Have you been
  /// diagnosed with …?") are allowed when true.
  final bool excused;
}

RegExp _ci(String pattern) => RegExp(pattern, caseSensitive: false);

final _rules = [
  _Rule('diagnosis', _ci(r'\bdiagnos\w*')),
  _Rule(
    'treatment or cure',
    _ci(
      r'\b(treat(s|ed|ing|ments?)?(?!\s+(this|it|that|these|them)\s+as\b)|'
      r'cur(e|es|ed|ing)|heal(s|ed|ing)?)\b',
    ),
  ),
  _Rule(
    'condition name',
    _ci(
      r'\b(kyphosis|lordosis|scoliosis|crossed syndrome|'
      r'forward head posture|impingement|tendin(itis|opathy)|bursitis|'
      r'herniat\w*|sciatica|arthritis|dysfunction(al)?|'
      r'muscle imbalances?)\b',
    ),
  ),
  _Rule(
    'telling the user what they have',
    _ci(
      r"\byou('ve|\s+(may\s+|might\s+|likely\s+|probably\s+)?have)"
      r'(\s+got)?\s+(a|an|tight|weak|poor|bad|rounded|short|overactive|'
      r'underactive|inhibited|stiff|tilted|anterior|posterior|forward|'
      r'hunched|slouched|lazy|dysfunctional)\b'
      r'|\byou\s+(may\s+|might\s+)?suffer\s+from\b',
    ),
  ),
  _Rule(
    'naming a cause',
    _ci(
      r'\b(caused by|the cause of|root cause|because of your|because your|'
      r'due to your|comes from|results from|is a result of|stems from)\b',
    ),
    excused: false,
  ),
  _Rule(
    'promising a fix',
    _ci(
      r'\b(fix(es|ing)?|corrects?|reverses?)\s+your\s+'
      r'(posture|back|spine|shoulders?|hips?|pain)\b',
    ),
    excused: false,
  ),
  // D32: no evidence that a single exercise changes posture, so copy must
  // not promise it. Neutral wording ("posture check", "head angle",
  // "your posture over time") is not matched.
  _Rule(
    'posture-improvement claim',
    _ci(
      r'\b(improv\w*\s+(\w+\s+){0,2}posture|'
      r'posture\s+(will\s+|can\s+)?improv\w*|'
      r'better\s+posture|posture[\s-]+corrections?|'
      r'for\s+(your\s+|an?\s+)?((anterior|posterior)\s+)?'
      r'(round(ed)?\s+shoulders|pelvic\s+tilt))\b',
    ),
  ),
];

final _negation = _ci(
  r"\b(not|no|never|cannot|can't|doesn't|don't|isn't|won't|nor)\b",
);

/// Words that may sit between a negation and the word it negates, across
/// commas, in a disclaimer list: "does not diagnose, treat or assess".
final _disclaimerGap = _ci(
  r'^[\s,]*((a|an|the|or|and|nor|medical|diagnos\w*|treat\w*|cur\w*|'
  r'assess\w*)[\s,]+)*$',
);

/// Whether a negation close before [hitStart] in [sentence] negates the hit.
bool _negated(String sentence, int hitStart) {
  final before = sentence.substring(0, hitStart);
  for (final n in _negation.allMatches(before).toList().reversed) {
    final gap = before.substring(n.end);
    // At most four words between the negation and the hit.
    if (RegExp(r'\S+').allMatches(gap).length > 4) return false;
    if (!gap.contains(RegExp('[,;:]')) || _disclaimerGap.hasMatch(gap)) {
      return true;
    }
  }
  return false;
}

/// Splits on `.`, `!` or `?` followed by a capital letter, so "e.g. chemo"
/// and "(e.g. …)?" stay in one sentence.
List<String> _sentences(String text) => text
    .split(RegExp(r'''(?<=[.!?]["')]?)\s+(?=["'(]?[A-Z])'''))
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .toList();

/// Violations in [text], one entry per banned phrase found.
List<String> _violations(String raw) {
  // Typographic and escaped apostrophes count as plain ones.
  final text = raw.replaceAll('’', "'").replaceAll(r"\'", "'");
  final found = <String>[];
  for (final sentence in _sentences(text)) {
    final isQuestion = RegExp(r'''\?["')]*$''').hasMatch(sentence);
    for (final rule in _rules) {
      for (final hit in rule.pattern.allMatches(sentence)) {
        final excused =
            rule.excused && (isQuestion || _negated(sentence, hit.start));
        if (!excused) found.add('${rule.name}: "$sentence"');
      }
    }
  }
  return found;
}

/// JSON keys that hold developer notes or identifiers, not user copy.
const _nonCopyKeys = {'source', 'notes', 'id', 'version', 'status'};

Iterable<String> _jsonCopy(Object? node, [String? key]) sync* {
  if (node is String && !_nonCopyKeys.contains(key)) {
    yield node;
  } else if (node is List) {
    for (final e in node) {
      yield* _jsonCopy(e, key);
    }
  } else if (node is Map) {
    for (final e in node.entries) {
      yield* _jsonCopy(e.value, e.key as String);
    }
  }
}

const _literal = r"""(?:'(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")""";

/// String literals in Dart [source], whole-line `//` comments removed and
/// adjacent literals joined (`'does not diagnose, ' 'treat or …'` is one
/// string). Block comments are left in: at worst they add false positives,
/// whereas stripping `/* … */` could delete code after an `'assets/*'`
/// literal and hide real copy.
Iterable<String> _dartCopy(String source) sync* {
  final code = source.replaceAll(RegExp(r'^\s*//.*$', multiLine: true), '');
  for (final run in RegExp('$_literal(?:\\s*$_literal)*').allMatches(code)) {
    yield RegExp(_literal)
        .allMatches(run.group(0)!)
        .map((l) => l.group(0)!.substring(1, l.group(0)!.length - 1))
        .join();
  }
}

List<File> _dartFiles() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

void main() {
  group('the copy rules', () {
    for (final ok in [
      'It is not a diagnosis or treatment.',
      'It does not diagnose, treat or assess any condition.',
      'This app doesn’t diagnose anything.',
      'Have you been diagnosed with osteoporosis?',
      'Have you been treated for cancer (e.g. chemotherapy)?',
      'How much time do you have for each session?',
      'Correct your form: keep your knee over your foot.',
      'Do a small posterior pelvic tilt before you lift.',
      'Treat this as a warm-up.',
      'Because you said your shoulders feel stiff, we added a mobility set.',
      // D32: neutral posture-check wording the planned feature needs.
      'Posture check: stand side-on so the camera sees your head and shoulders.',
      'Your head angle and shoulder position are compared with your earlier checks.',
      'See how your posture over time compares with your earlier checks.',
      'The posture check measures shoulder position, not a cause.',
      // Negated or asked: a disclaimer or question is allowed.
      'This exercise does not improve your posture.',
      'Does this exercise improve your posture?',
      'This split squat is not for pelvic tilt.',
    ]) {
      test('allows: $ok', () => expect(_violations(ok), isEmpty));
    }
    for (final bad in [
      'You have upper crossed syndrome.',
      'You have tight hip flexors.',
      'You’ve got rounded shoulders.',
      "You've got a weak core.",
      'You may have an anterior pelvic tilt.',
      'This exercise treats shoulder pain.',
      "Don't worry, this treats stiffness.",
      "Because you said you can't reach overhead, you may have a "
          'shoulder impingement.',
      'Your slouch is caused by weak glutes.',
      'Because your glutes are weak, we add bridges.',
      'Based on your answers we diagnose a muscle imbalance.',
      'Ten minutes a day fixes your posture.',
      'Previous diagnosis of osteoporosis.',
      'This exercise will improve your posture.',
      'Improving your posture takes a few weeks.',
      'Daily practice improves posture.',
      'Use this for better posture.',
      'This gives you a posture correction in ten minutes.',
      'This exercise is for rounded shoulders.',
      'Do this one for pelvic tilt.',
      // Variants found in review: extra words, reversed order, nouns,
      // hyphens, and adjectives before the purpose.
      'Wall slides improve your overall posture.',
      'This will improve your shoulder posture.',
      'Your posture will improve.',
      'Posture improvement in four weeks.',
      'Helps with posture-correction.',
      'Daily posture corrections.',
      'This exercise is for anterior pelvic tilt.',
      'This exercise is for round shoulders.',
      'This exercise is for your rounded shoulders.',
    ]) {
      test('flags: $bad', () => expect(_violations(bad), isNotEmpty));
    }
  });

  test('content assets make no diagnosis, cause or cure claim (NF-6)', () {
    final files = [
      ...Directory('assets/exercises').listSync(),
      ...Directory('assets/programme').listSync(),
    ].whereType<File>().where((f) => f.path.endsWith('.json')).toList();
    expect(files, isNotEmpty);
    expect([
      for (final f in files)
        for (final s in _jsonCopy(jsonDecode(f.readAsStringSync())))
          for (final v in _violations(s)) '${f.path}: $v',
    ], isEmpty);
  });

  test('app strings make no diagnosis, cause or cure claim (NF-6)', () {
    final files = _dartFiles();
    expect(files, isNotEmpty);
    expect([
      for (final f in files)
        for (final s in _dartCopy(f.readAsStringSync()))
          for (final v in _violations(s)) '${f.path}: $v',
    ], isEmpty);
  });

  test(
    'lib/ has no triple-quoted strings (the copy guard cannot scan them)',
    () {
      expect([
        for (final f in _dartFiles())
          if (f.readAsStringSync().contains(
            RegExp(
              r"'''|"
              '"""',
            ),
          ))
            f.path,
      ], isEmpty);
    },
  );
}
