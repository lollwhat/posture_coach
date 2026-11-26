import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';

/// The shipped intake and programme data at the app root (RE-3).
const programmeAssetDir = '../../assets/programme';

String shippedQuestionnaireSource() =>
    File('$programmeAssetDir/intake_questions.json').readAsStringSync();

String shippedRuleTableSource() =>
    File('$programmeAssetDir/programme_rules.json').readAsStringSync();

ProgrammeRuleEngine shippedEngine() => ProgrammeRuleEngine(
  questionnaire: IntakeQuestionnaire.parse(shippedQuestionnaireSource()),
  table: ProgrammeRuleTable.parse(shippedRuleTableSource()),
);

final answeredAt = DateTime.utc(2026, 11, 16);

/// "No" to every red-flag question.
Map<String, bool> allClear(IntakeQuestionnaire q) => {
  for (final rf in q.redFlagQuestions) rf.id: false,
};

/// Every allowed region selection: each single region and each pair.
List<Set<String>> regionSelections(IntakeQuestionnaire q) {
  final ids = [for (final r in q.regions) r.id];
  return [
    for (final id in ids) {id},
    for (var i = 0; i < ids.length; i++)
      for (var j = i + 1; j < ids.length; j++) {ids[i], ids[j]},
  ];
}

/// Every complete set of answers for [regions].
List<Map<String, String>> answerCombinations(
  IntakeQuestionnaire q,
  Set<String> regions,
) {
  var combos = [<String, String>{}];
  for (final question in q.questionsFor(regions)) {
    combos = [
      for (final c in combos)
        for (final o in question.options) {...c, question.id: o.id},
    ];
  }
  return combos;
}

/// Every complete intake that passes the red-flag check.
List<IntakeResponse> allClearedResponses(IntakeQuestionnaire q) => [
  for (final regions in regionSelections(q))
    for (final answers in answerCombinations(q, regions))
      IntakeResponse(
        answeredAt: answeredAt,
        regions: regions,
        redFlagAnswers: allClear(q),
        answers: answers,
      ),
];

/// Every yes / no / unanswered pattern over the red-flag questions except
/// the one that passes (all "no").
List<Map<String, bool>> blockingRedFlagPatterns(IntakeQuestionnaire q) {
  var patterns = [<String, bool>{}];
  for (final rf in q.redFlagQuestions) {
    patterns = [
      for (final p in patterns) ...[
        {...p, rf.id: true},
        {...p, rf.id: false},
        p,
      ],
    ];
  }
  final clear = q.redFlagQuestions.length;
  return [
    for (final p in patterns)
      if (!(p.length == clear && !p.containsValue(true))) p,
  ];
}

/// A deep copy, as plain decoded JSON, that can be edited freely.
Map<String, Object?> copyJson(Map<String, Object?> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, Object?>;

/// The red-flag levels of the demo questionnaire's questions, in order: one
/// of each level, urgent first (D27).
const demoRedFlagLevels = {
  'rf1': RedFlagLevel.urgent,
  'rf2': RedFlagLevel.checkFirst,
  'rf3': RedFlagLevel.outOfScope,
};

/// Advice for every level; each title is `Advice <level>`.
Map<String, Object?> redFlagAdviceJson({String status = 'reviewed'}) => {
  for (final level in RedFlagLevel.values)
    level.name: {
      'title': 'Advice ${level.name}',
      'body': ['Test advice for ${level.name}.'],
      'status': status,
      'source': 't',
    },
};

/// A small made-up questionnaire with easy numbers. Regions `a` and `b`,
/// three red-flag questions (one per level, see [demoRedFlagLevels]), and
/// session times of 1, 2, 3, 4 and 60 minutes.
Map<String, Object?> demoQuestionnaireJson() => copyJson({
  'questionnaireVersion': 't1',
  'status': 'reviewed',
  'regions': [
    {'id': 'a', 'label': 'Region A'},
    {'id': 'b', 'label': 'Region B'},
  ],
  'redFlagQuestions': [
    for (final MapEntry(key: id, value: level) in demoRedFlagLevels.entries)
      {
        'id': id,
        'text': 'Test question',
        'status': 'reviewed',
        'source': 't',
        'level': level.name,
      },
  ],
  'redFlagAdvice': redFlagAdviceJson(),
  'questions': [
    {
      'id': 'time',
      'status': 'reviewed',
      'kind': 'sessionTime',
      'text': 'Time?',
      'options': [
        for (final (id, minutes) in [
          ('one', 1),
          ('two', 2),
          ('three', 3),
          ('four', 4),
          ('long', 60),
        ])
          {'id': id, 'label': id, 'minutes': minutes},
      ],
    },
    {
      'id': 'extra',
      'status': 'reviewed',
      'kind': 'context',
      'text': 'Extra?',
      'options': _yesNo,
    },
    {
      'id': 'boost',
      'status': 'reviewed',
      'kind': 'emphasis',
      'region': 'a',
      'text': 'Boost?',
      'options': _yesNo,
    },
  ],
});

const _yesNo = [
  {'id': 'yes', 'label': 'Yes'},
  {'id': 'no', 'label': 'No'},
];

/// A made-up rule table for [demoQuestionnaireJson]. With one second per rep
/// and no rest or setup, an exercise lasts sets x reps (or hold) seconds:
/// `a_core1`, `a_core2`: 3 x 20 s; `a_stretch`: 30 s; `b_core`: 2 x 30 s;
/// `general_mobility`: 30 s.
Map<String, Object?> demoTableJson() => copyJson({
  'ruleTableVersion': 't-7',
  'status': 'reviewed',
  'timing': {
    'secondsPerRep': 1,
    'restSecondsBetweenSets': 0,
    'setupSecondsPerExercise': 0,
    'status': 'reviewed',
    'source': 'test',
  },
  'exercises': [
    _exercise('a_core1', 'a', 'strengthening', {'sets': 3, 'reps': 20}),
    _exercise('a_core2', 'a', 'strengthening', {'sets': 3, 'reps': 20}),
    _exercise('a_stretch', 'a', 'stretching', {'sets': 1, 'holdSeconds': 30}),
    _exercise('b_core', 'b', 'strengthening', {'sets': 2, 'reps': 30}),
    _exercise('general_mobility', null, 'mobility', {
      'sets': 1,
      'holdSeconds': 30,
    }),
  ],
  'basePrograms': {
    'a': [
      {'exercise': 'a_core1', 'reason': 'Because you said A.'},
      {'exercise': 'a_core2', 'reason': 'Because you said A.'},
      {'exercise': 'a_stretch', 'reason': 'Because you said A.'},
    ],
    'b': [
      {'exercise': 'b_core', 'reason': 'Because you said B.'},
    ],
  },
  'rules': [
    {
      'id': 'boost_a',
      'when': {
        'question': 'boost',
        'anyOf': ['yes'],
      },
      'then': [
        {
          'action': 'addSets',
          'region': 'a',
          'block': 'strengthening',
          'sets': 1,
        },
      ],
      'reason': 'Because you said boost.',
      'status': 'reviewed',
      'source': 'test',
    },
    {
      'id': 'extra_mobility',
      'when': {
        'question': 'extra',
        'anyOf': ['yes'],
      },
      'then': [
        {'action': 'addExercise', 'exercise': 'general_mobility'},
      ],
      'reason': 'Because you said extra.',
      'status': 'reviewed',
      'source': 'test',
    },
  ],
});

Map<String, Object?> _exercise(
  String id,
  String? region,
  String block,
  Map<String, Object?> dosage,
) => {
  'id': id,
  'name': 'Name of $id',
  'region': region,
  'block': block,
  'dosage': {'minSets': 1, ...dosage},
  'status': 'reviewed',
  'source': 'test',
};

ProgrammeRuleEngine demoEngine({
  Map<String, Object?>? questionnaire,
  Map<String, Object?>? table,
}) => ProgrammeRuleEngine(
  questionnaire: IntakeQuestionnaire.fromJson(
    questionnaire ?? demoQuestionnaireJson(),
  ),
  table: ProgrammeRuleTable.fromJson(table ?? demoTableJson()),
);

/// A complete, cleared intake for the demo data.
IntakeResponse demoResponse({
  Set<String> regions = const {'a'},
  String time = 'long',
  String extra = 'no',
  String boost = 'no',
  Map<String, bool> redFlags = const {'rf1': false, 'rf2': false, 'rf3': false},
}) => IntakeResponse(
  answeredAt: answeredAt,
  regions: regions,
  redFlagAnswers: redFlags,
  answers: {
    'time': time,
    'extra': extra,
    if (regions.contains('a')) 'boost': boost,
  },
);
