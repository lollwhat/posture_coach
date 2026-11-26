/// Property tests for the red-flag gate (IQ-2, NF-7, O5).
///
/// `red_flag_gate_test.dart` checks every yes / no / unanswered pattern, but
/// only for the two fixed questionnaires (demo and shipped). These tests
/// vary what that one holds fixed: the number, ids and order of the red-flag
/// questions, answers keyed by ids the questionnaire does not have
/// (including near-misses of real ids), the insertion order of the answer
/// maps, and missing or invalid answers to the other questions. Each
/// property is checked against a small reference model ([_expected]) on
/// thousands of generated cases, plus fixed edge cases.
///
/// Generation uses a seeded [Random], so every run checks the same cases
/// and a failure names the case. There is no shrinking: the cases are kept
/// small instead (at most 7 red-flag questions).
library;

import 'dart:math';

import 'package:coach_core/coach_core.dart';
import 'package:test/test.dart';

import 'rules_support.dart';

/// Generated cases per property per seed.
const _cases = 500;
const _seeds = [1, 2, 3, 4];

/// The outcome the spec requires, as a comparable string:
/// `advice [ids] <level>: <title>`, `incomplete [ids]`, `rejected` or
/// `programme`.
///
/// The red-flag gate decides first (IQ-2, NF-7): any "yes" is advice
/// naming every "yes" in questionnaire order, at the most urgent level
/// answered "yes", with the own advice of the first such question if it has
/// one and the level's advice otherwise (D27); otherwise any unanswered
/// red-flag question is incomplete. Only after an explicit "no" to every
/// red-flag question may the rest of the intake decide: an unknown region,
/// red-flag id, question or option is rejected; a missing answer is
/// incomplete; otherwise a programme.
String _expected(IntakeQuestionnaire q, IntakeResponse r) {
  final redFlagIds = [for (final rf in q.redFlagQuestions) rf.id];
  final yes = [
    for (final id in redFlagIds)
      if (r.redFlagAnswers[id] == true) id,
  ];
  if (yes.isNotEmpty) {
    // Levels counted by hand rather than with the enum's order helpers, so
    // a slip there is caught.
    const urgency = {'urgent': 0, 'checkFirst': 1, 'outOfScope': 2};
    final answered = [
      for (final rf in q.redFlagQuestions)
        if (r.redFlagAnswers[rf.id] == true) rf,
    ];
    final top = answered
        .map((rf) => urgency[rf.level.name]!)
        .reduce((a, b) => a < b ? a : b);
    final first = answered.firstWhere((rf) => urgency[rf.level.name] == top);
    final advice = first.advice ?? q.redFlagAdvice[first.level]!;
    return 'advice $yes ${first.level.name}: ${advice.title}';
  }
  final missing = [
    for (final id in redFlagIds)
      if (!r.redFlagAnswers.containsKey(id)) id,
  ];
  if (missing.isNotEmpty) return 'incomplete $missing';

  final regionIds = {for (final region in q.regions) region.id};
  final rejected =
      r.regions.any((region) => !regionIds.contains(region)) ||
      r.redFlagAnswers.keys.any((id) => !redFlagIds.contains(id)) ||
      r.answers.entries.any((e) => q.question(e.key)?.option(e.value) == null);
  if (rejected) return 'rejected';
  final unanswered = [
    for (final question in q.questionsFor(r.regions))
      if (!r.answers.containsKey(question.id)) question.id,
  ];
  if (unanswered.isNotEmpty) return 'incomplete $unanswered';
  return 'programme';
}

/// What [ProgrammeRuleEngine.generate] did, in the form of [_expected].
/// Only [ArgumentError] counts as a rejection; any other throw fails.
String _actual(ProgrammeRuleEngine engine, IntakeResponse r) {
  try {
    return switch (engine.generate(r)) {
      ProfessionalAdvice(
        :final redFlagQuestionIds,
        :final level,
        :final advice,
      ) =>
        'advice $redFlagQuestionIds ${level.name}: ${advice.title}',
      IntakeIncomplete(:final unansweredQuestionIds) =>
        'incomplete $unansweredQuestionIds',
      ProgrammeGenerated() => 'programme',
    };
  } on ArgumentError {
    return 'rejected';
  }
}

typedef _Case = ({ProgrammeRuleEngine engine, IntakeResponse response});

String _describe(_Case c) =>
    'red flags ${[for (final rf in c.engine.questionnaire.redFlagQuestions) '${rf.id}:${rf.level.name}${rf.advice == null ? '' : '+own'}']}, '
    'answers ${c.response.redFlagAnswers}, regions ${c.response.regions}, '
    'other answers ${c.response.answers}';

IntakeResponse _with(
  IntakeResponse r, {
  Map<String, bool>? redFlags,
  Map<String, String>? answers,
}) => IntakeResponse(
  answeredAt: r.answeredAt,
  regions: r.regions,
  redFlagAnswers: redFlags ?? r.redFlagAnswers,
  answers: answers ?? r.answers,
);

Map<K, V> _shuffled<K, V>(Map<K, V> m, Random rng) =>
    Map.fromEntries(m.entries.toList()..shuffle(rng));

class _Generator {
  _Generator(int seed) : _rng = Random(seed);
  final Random _rng;

  T _pick<T>(List<T> xs) => xs[_rng.nextInt(xs.length)];
  bool _chance(double p) => _rng.nextDouble() < p;

  /// The demo questionnaire with 1 to 7 red-flag questions, random ids in
  /// random order, random levels (most urgent first, as loading requires) and sometimes a question's own advice. The rule table
  /// never reads red-flag questions, so the demo table still fits.
  ProgrammeRuleEngine engine() {
    final n = 1 + _rng.nextInt(7);
    final ids = <String>{};
    while (ids.length < n) {
      ids.add('rf_${_rng.nextInt(1000)}');
    }
    // Loading requires the most urgent levels first.
    final ordered = [for (var i = 0; i < n; i++) _pick(RedFlagLevel.values)]
      ..sort((a, b) => a.index.compareTo(b.index));
    final json = demoQuestionnaireJson()
      ..['redFlagQuestions'] = [
        for (final (i, id) in ids.indexed)
          {
            'id': id,
            'text': 'Test question?',
            'status': 'reviewed',
            'source': 't',
            'level': ordered[i].name,
            if (_chance(0.3))
              'advice': {
                'title': 'Own advice of $id',
                'body': ['Own advice.'],
              },
          },
      ];
    return demoEngine(questionnaire: json);
  }

  /// An id the questionnaire does not have. Half the time a near-miss of a
  /// real red-flag id, to catch prefix, case or whitespace slips.
  String _foreignId(IntakeQuestionnaire q) {
    final real = {for (final rf in q.redFlagQuestions) rf.id};
    while (true) {
      final base = _pick(real.toList());
      final id = _chance(0.5)
          ? 'stale_${_rng.nextInt(1000)}'
          : _pick(['${base}0', base.toUpperCase(), '$base ', ' $base']);
      if (!real.contains(id)) return id;
    }
  }

  /// A response to [engine]'s questionnaire. Red-flag answers are yes, no
  /// or missing per question, sometimes with answers for foreign ids,
  /// inserted in random order. Sometimes several questions are "yes", so
  /// the most urgent level has to be chosen among them. The other answers are sometimes incomplete
  /// or invalid, and the region sometimes unknown.
  _Case response(ProgrammeRuleEngine engine) {
    final q = engine.questionnaire;

    // Bias towards "no" so that cleared and near-cleared cases are common.
    final yesRate = _chance(0.2) ? 0.6 : 0.15;
    final entries = <MapEntry<String, bool>>[
      for (final rf in q.redFlagQuestions)
        if (_chance(0.85)) MapEntry(rf.id, _chance(yesRate)),
    ];
    if (_chance(0.2)) {
      for (var i = 0, n = 1 + _rng.nextInt(2); i < n; i++) {
        entries.add(MapEntry(_foreignId(q), _chance(0.5)));
      }
    }
    if (_chance(0.1)) {
      // A red-flag answer keyed by an ordinary question's id.
      entries.add(MapEntry(_pick(q.questions).id, _chance(0.5)));
    }
    entries.shuffle(_rng);

    var regions = _pick(regionSelections(q));
    if (_chance(0.05)) regions = {'unknown_region'};
    final answers = Map.of(_pick(answerCombinations(q, regions)));
    if (_chance(0.15) && answers.isNotEmpty) {
      answers.remove(_pick(answers.keys.toList()));
    }
    if (_chance(0.1) && answers.isNotEmpty) {
      answers[_pick(answers.keys.toList())] = 'not_an_option';
    }
    if (_chance(0.05)) answers['not_a_question'] = 'yes';

    return (
      engine: engine,
      response: IntakeResponse(
        answeredAt: answeredAt,
        regions: regions,
        redFlagAnswers: Map.fromEntries(entries),
        answers: answers,
      ),
    );
  }

  /// Fixed edge cases the weighting reaches only by chance: no red-flag
  /// answers at all, and none for real questions but a foreign "yes" or
  /// "no".
  Iterable<_Case> edges(ProgrammeRuleEngine engine) sync* {
    final base = response(engine).response;
    for (final redFlags in [
      <String, bool>{},
      {_foreignId(engine.questionnaire): true},
      {_foreignId(engine.questionnaire): false},
    ]) {
      yield (engine: engine, response: _with(base, redFlags: redFlags));
    }
  }

  Iterable<_Case> cases({required bool shipped}) sync* {
    final fixed = shipped ? shippedEngine() : null;
    for (var i = 0; i < _cases; i++) {
      final engine = fixed ?? this.engine();
      yield response(engine);
      if (i % 50 == 0) yield* edges(engine);
    }
  }
}

void main() {
  for (final shipped in [false, true]) {
    final data = shipped
        ? 'shipped questionnaire'
        : 'random red-flag questions';

    group('red-flag gate properties on $data', () {
      for (final seed in _seeds) {
        test('a programme only ever follows an explicit "no" to every '
            'red-flag question, and no unknown red-flag answers '
            '(seed $seed)', () {
          var programmes = 0;
          for (final c in _Generator(seed).cases(shipped: shipped)) {
            if (_actual(c.engine, c.response) != 'programme') continue;
            programmes++;
            final q = c.engine.questionnaire;
            final answers = c.response.redFlagAnswers;
            for (final rf in q.redFlagQuestions) {
              expect(answers[rf.id], isFalse, reason: _describe(c));
            }
            expect(answers.keys.toSet(), {
              for (final rf in q.redFlagQuestions) rf.id,
            }, reason: _describe(c));
          }
          // Not vacuous: programmes are reached.
          expect(programmes, greaterThan(_cases ~/ 20));
        });

        test('the outcome matches the reference model (seed $seed)', () {
          final seen = <String, int>{};
          for (final c in _Generator(seed).cases(shipped: shipped)) {
            final expected = _expected(c.engine.questionnaire, c.response);
            expect(
              _actual(c.engine, c.response),
              expected,
              reason: _describe(c),
            );
            final kind = expected.split(' ').first;
            seen[kind] = (seen[kind] ?? 0) + 1;
          }
          // Every outcome is reached often, or the property is thin.
          for (final kind in [
            'advice',
            'incomplete',
            'rejected',
            'programme',
          ]) {
            expect(seen[kind] ?? 0, greaterThan(_cases ~/ 20), reason: kind);
          }
        });

        test('changing any one red-flag answer to "yes" gives professional '
            'advice naming every "yes" in order, at the most urgent level '
            'answered "yes" (seed $seed)', () {
          for (final c in _Generator(seed).cases(shipped: shipped)) {
            final q = c.engine.questionnaire;
            for (final rf in q.redFlagQuestions) {
              final flipped = _with(
                c.response,
                redFlags: {...c.response.redFlagAnswers, rf.id: true},
              );
              final expected = _expected(q, flipped);
              expect(expected, startsWith('advice'));
              expect(
                _actual(c.engine, flipped),
                expected,
                reason: '${rf.id} -> yes; ${_describe(c)}',
              );
            }
          }
        });

        test(
          'every level the questionnaire has is reported, including when a '
          'less urgent "yes" comes first or several are "yes"; the shipped set '
          'has no urgent question, so urgent is never reported there (seed $seed)',
          () {
            final levels = <String, int>{};
            var mixed = 0;
            var ownAdvice = 0;
            for (final c in _Generator(seed).cases(shipped: shipped)) {
              if (_actual(c.engine, c.response) case final a
                  when a.startsWith('advice')) {
                final result =
                    c.engine.generate(c.response) as ProfessionalAdvice;
                levels.update(
                  result.level.name,
                  (n) => n + 1,
                  ifAbsent: () => 1,
                );
                final yesLevels = {
                  for (final id in result.redFlagQuestionIds)
                    c.engine.questionnaire.redFlagQuestion(id)!.level,
                };
                if (yesLevels.length > 1) mixed++;
                if (c.engine.questionnaire.redFlagQuestions.any(
                  (rf) =>
                      rf.advice != null && identical(rf.advice, result.advice),
                )) {
                  ownAdvice++;
                }
              }
            }
            // Not vacuous: the level choice is exercised. The shipped
            // questionnaire has no urgent question (the developer's choice, so
            // no urgent level can be reported), and the demo has all three.
            final present = shipped
                ? {RedFlagLevel.checkFirst, RedFlagLevel.outOfScope}
                : RedFlagLevel.values.toSet();
            for (final level in RedFlagLevel.values) {
              if (present.contains(level)) {
                expect(
                  levels[level.name] ?? 0,
                  greaterThan(_cases ~/ 50),
                  reason: level.name,
                );
              } else {
                expect(levels[level.name] ?? 0, 0, reason: level.name);
              }
            }
            expect(mixed, greaterThan(_cases ~/ 50));
            if (!shipped) expect(ownAdvice, greaterThan(_cases ~/ 50));
          },
        );

        test('the outcome does not depend on the order answers were given '
            '(seed $seed)', () {
          final rng = Random(seed);
          for (final c in _Generator(seed).cases(shipped: shipped)) {
            final reordered = _with(
              c.response,
              redFlags: _shuffled(c.response.redFlagAnswers, rng),
              answers: _shuffled(c.response.answers, rng),
            );
            expect(
              _actual(c.engine, reordered),
              _actual(c.engine, c.response),
              reason: _describe(c),
            );
          }
        });
      }
    });
  }
}
