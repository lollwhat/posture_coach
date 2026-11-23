import '../coaching/json_read.dart';
import 'content_status.dart';

/// A body area the user can pick as a concern (IQ-1), e.g. shoulders.
final class ConcernRegion {
  ConcernRegion({required this.id, required this.label}) {
    checkId(id, 'Region');
  }

  factory ConcernRegion.fromJson(Map<String, Object?> json) => ConcernRegion(
    id: readString(json, 'id', 'Region'),
    label: readText(json, 'label', 'Region'),
  );

  final String id;

  /// Shown to the user.
  final String label;
}

/// One answer the user can pick for an [IntakeQuestion].
final class AnswerOption {
  AnswerOption({required this.id, required this.label, this.minutes}) {
    checkId(id, 'Option');
    if (minutes case final m? when m <= 0) {
      throw FormatException('Option $id: "minutes" must be above zero');
    }
  }

  factory AnswerOption.fromJson(Map<String, Object?> json) => AnswerOption(
    id: readString(json, 'id', 'Option'),
    label: readText(json, 'label', 'Option'),
    minutes: readOptionalInt(json, 'minutes', 'Option'),
  );

  final String id;

  /// Shown to the user.
  final String label;

  /// The session length this answer stands for. Set on every option of the
  /// [QuestionKind.sessionTime] question and on no other.
  final int? minutes;
}

/// What an [IntakeQuestion] is for.
enum QuestionKind {
  /// About the user's day (IQ-3). v1 ships none: daily sitting time was
  /// removed (D28).
  context,

  /// Time available per session (IQ-3). Its answer is the programme's time
  /// limit (RE-4). A questionnaire has exactly one.
  sessionTime,

  /// About one concern region; asked only if that region is selected (IQ-4).
  emphasis;

  /// Throws [FormatException] for an unknown name.
  static QuestionKind fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown question kind "$name"'));
}

/// A single-choice intake question. Its answer tunes programme emphasis; it
/// never names a cause or condition (D4).
final class IntakeQuestion {
  IntakeQuestion({
    required this.id,
    required this.kind,
    required this.text,
    required this.status,
    required List<AnswerOption> options,
    this.region,
  }) : options = List.unmodifiable(options) {
    checkId(id, 'Question');
    if (text.trim().isEmpty) {
      throw FormatException('Question $id: "text" must not be empty');
    }
    if (this.options.length < 2) {
      throw FormatException('Question $id: needs at least two options');
    }
    final ids = <String>{};
    for (final o in this.options) {
      if (!ids.add(o.id)) {
        throw FormatException('Question $id: option "${o.id}" repeats');
      }
      if ((kind == QuestionKind.sessionTime) != (o.minutes != null)) {
        throw FormatException(
          'Question $id: "minutes" belongs on every option of the '
          'sessionTime question and on no other (option "${o.id}")',
        );
      }
    }
    if ((kind == QuestionKind.emphasis) != (region != null)) {
      throw FormatException(
        'Question $id: an emphasis question names a region; others do not',
      );
    }
  }

  factory IntakeQuestion.fromJson(Map<String, Object?> json) => IntakeQuestion(
    id: readString(json, 'id', 'Question'),
    kind: QuestionKind.fromName(readString(json, 'kind', 'Question')),
    text: readString(json, 'text', 'Question'),
    status: ContentStatus.fromName(readString(json, 'status', 'Question')),
    region: switch (json['region']) {
      null => null,
      final String s => s,
      _ => throw const FormatException('Question: "region" must be a string'),
    },
    options: [
      for (final o in readMaps(json, 'options', 'Question'))
        AnswerOption.fromJson(o),
    ],
  );

  final String id;
  final QuestionKind kind;

  /// Shown to the user.
  final String text;

  /// Review status of the wording and options.
  final ContentStatus status;

  /// The region an emphasis question belongs to; null for other kinds.
  final String? region;

  /// In data order. Unmodifiable.
  final List<AnswerOption> options;

  /// The option with [optionId], or null.
  AnswerOption? option(String optionId) {
    for (final o in options) {
      if (o.id == optionId) return o;
    }
    return null;
  }
}

/// How soon a red-flag "yes" needs a professional, and so which advice the
/// user sees (D27). Declared from most to least urgent: a lower [index] is
/// more urgent.
enum RedFlagLevel {
  /// Seek urgent or emergency medical care now, with a local emergency step.
  urgent,

  /// Speak to a doctor or physiotherapist before starting.
  checkFirst,

  /// This app is not designed for the user's situation; follow their
  /// clinician's advice.
  outOfScope;

  /// Whether this level needs a professional sooner than [other].
  bool isMoreUrgentThan(RedFlagLevel other) => index < other.index;

  /// Throws [FormatException] for an unknown name.
  static RedFlagLevel fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown red-flag level "$name"'));
}

/// What the professional-advice screen shows after a red-flag "yes" (D27).
/// The wording is data (RE-3); the screen adds only that no programme was
/// created and that the app does not diagnose.
final class RedFlagAdvice {
  RedFlagAdvice({
    required this.title,
    required List<String> body,
    required this.status,
    required this.source,
  }) : body = List.unmodifiable(body) {
    if (title.trim().isEmpty) {
      throw const FormatException('Red-flag advice: "title" must not be empty');
    }
    if (this.body.isEmpty || this.body.any((p) => p.trim().isEmpty)) {
      throw const FormatException(
        'Red-flag advice: "body" needs at least one non-empty paragraph',
      );
    }
  }

  /// Reads `title` and `body`. [status] and [source] are read from [json]
  /// unless given, as they are for a question's own advice, which shares
  /// the question's.
  factory RedFlagAdvice.fromJson(
    Map<String, Object?> json, {
    ContentStatus? status,
    String? source,
  }) {
    const type = 'Red-flag advice';
    return RedFlagAdvice(
      title: readString(json, 'title', type),
      body: readStrings(json, 'body', type),
      status:
          status ?? ContentStatus.fromName(readString(json, 'status', type)),
      source: source ?? readText(json, 'source', type),
    );
  }

  /// Shown as the heading.
  final String title;

  /// Paragraphs, in order. Never empty. Unmodifiable.
  final List<String> body;

  final ContentStatus status;

  /// Where the wording came from, or the `TODO(content)` note.
  final String source;
}

/// A yes/no safety question (IQ-2). A "yes" stops the flow: the user is
/// shown the advice for the question's [level] and gets no programme
/// (NF-7, D27).
///
/// The answers are fixed as yes or no in code, not data, so no data edit can
/// turn a "yes" into anything other than a stop. Data sets only how urgent
/// the advice is.
final class RedFlagQuestion {
  RedFlagQuestion({
    required this.id,
    required this.text,
    required this.status,
    required this.source,
    required this.level,
    this.advice,
  }) {
    checkId(id, 'Red-flag question');
    if (text.trim().isEmpty) {
      throw FormatException('Red-flag question $id: "text" must not be empty');
    }
  }

  /// Throws [FormatException] if [json] is malformed, including a missing or
  /// unknown `level`.
  factory RedFlagQuestion.fromJson(Map<String, Object?> json) {
    const type = 'Red-flag question';
    final status = ContentStatus.fromName(readString(json, 'status', type));
    final source = readText(json, 'source', type);
    return RedFlagQuestion(
      id: readString(json, 'id', type),
      text: readString(json, 'text', type),
      status: status,
      source: source,
      level: RedFlagLevel.fromName(readString(json, 'level', type)),
      advice: switch (json['advice']) {
        null => null,
        final Map<String, Object?> m => RedFlagAdvice.fromJson(
          m,
          status: status,
          source: source,
        ),
        _ => throw const FormatException('$type: "advice" must be a map'),
      },
    );
  }

  final String id;

  /// Shown to the user. Drafted from a published source, cited in [source];
  /// never written by the developer alone. Not physiotherapist-confirmed
  /// (D21).
  final String text;

  final ContentStatus status;

  /// Where the wording came from, or the `TODO(content)` note.
  final String source;

  /// How urgent the advice after a "yes" is (D27).
  final RedFlagLevel level;

  /// This question's own advice, shown instead of the [level]'s, so the
  /// source's wording and urgency can be kept (D27). Null for the level's
  /// advice. Shares the question's [status] and [source].
  final RedFlagAdvice? advice;
}

/// The intake questionnaire, loaded from one JSON file (RE-3):
/// concern regions, red-flag questions and the context and emphasis
/// questions.
final class IntakeQuestionnaire {
  IntakeQuestionnaire({
    required this.version,
    required this.status,
    required List<ConcernRegion> regions,
    required List<RedFlagQuestion> redFlagQuestions,
    required Map<RedFlagLevel, RedFlagAdvice> redFlagAdvice,
    required List<IntakeQuestion> questions,
  }) : regions = List.unmodifiable(regions),
       redFlagQuestions = List.unmodifiable(redFlagQuestions),
       redFlagAdvice = Map.unmodifiable(redFlagAdvice),
       questions = List.unmodifiable(questions) {
    if (version.isEmpty) {
      throw const FormatException('questionnaire: empty version');
    }
    if (this.regions.isEmpty) {
      throw const FormatException('questionnaire: needs at least one region');
    }
    // Without a red-flag question the safety gate would pass everyone (NF-7).
    if (this.redFlagQuestions.isEmpty) {
      throw const FormatException(
        'questionnaire: needs at least one red-flag question',
      );
    }
    // Most urgent first: urgent, then check first, then out of scope. The
    // intake stops at the first "yes" (D27), so a less urgent question asked
    // earlier would hide a more urgent "yes" asked later.
    for (final (i, q) in this.redFlagQuestions.indexed.skip(1)) {
      final previous = this.redFlagQuestions[i - 1];
      if (q.level.isMoreUrgentThan(previous.level)) {
        throw FormatException(
          'questionnaire: red-flag question "${q.id}" (${q.level.name}) '
          'must come before every ${previous.level.name} question',
        );
      }
    }
    for (final level in RedFlagLevel.values) {
      if (!this.redFlagAdvice.containsKey(level)) {
        throw FormatException(
          'questionnaire: no red-flag advice for level "${level.name}"',
        );
      }
    }
    final regionIds = <String>{};
    for (final r in this.regions) {
      if (!regionIds.add(r.id)) {
        throw FormatException('questionnaire: region "${r.id}" repeats');
      }
    }
    final ids = <String>{};
    for (final id in [
      ...this.redFlagQuestions.map((q) => q.id),
      ...this.questions.map((q) => q.id),
    ]) {
      if (!ids.add(id)) {
        throw FormatException('questionnaire: question "$id" repeats');
      }
    }
    for (final q in this.questions) {
      if (q.region case final r? when !regionIds.contains(r)) {
        throw FormatException(
          'questionnaire: question "${q.id}" names unknown region "$r"',
        );
      }
    }
    final timeQuestions = this.questions.where(
      (q) => q.kind == QuestionKind.sessionTime,
    );
    if (timeQuestions.length != 1) {
      throw const FormatException(
        'questionnaire: needs exactly one sessionTime question',
      );
    }
    sessionTimeQuestion = timeQuestions.single;
  }

  /// Throws [FormatException] if [json] is malformed.
  factory IntakeQuestionnaire.fromJson(Map<String, Object?> json) =>
      IntakeQuestionnaire(
        version: readString(json, 'questionnaireVersion', 'questionnaire'),
        status: ContentStatus.fromName(
          readString(json, 'status', 'questionnaire'),
        ),
        regions: [
          for (final r in readMaps(json, 'regions', 'questionnaire'))
            ConcernRegion.fromJson(r),
        ],
        redFlagQuestions: [
          for (final q in readMaps(json, 'redFlagQuestions', 'questionnaire'))
            RedFlagQuestion.fromJson(q),
        ],
        redFlagAdvice: {
          for (final MapEntry(:key, :value) in readMap(
            json,
            'redFlagAdvice',
            'questionnaire',
          ).entries)
            RedFlagLevel.fromName(key): switch (value) {
              final Map<String, Object?> m => RedFlagAdvice.fromJson(m),
              _ => throw FormatException(
                'questionnaire: red-flag advice "$key" must be a map',
              ),
            },
        },
        questions: [
          for (final q in readMaps(json, 'questions', 'questionnaire'))
            IntakeQuestion.fromJson(q),
        ],
      );

  /// Parses the questionnaire file. Throws [FormatException] if malformed.
  factory IntakeQuestionnaire.parse(String source) =>
      IntakeQuestionnaire.fromJson(decodeJsonMap(source, 'questionnaire'));

  final String version;

  /// The file's own status. See [isPlaceholder].
  final ContentStatus status;

  /// In data order. Unmodifiable.
  final List<ConcernRegion> regions;

  /// Never empty. Ordered from most to least urgent level (D27).
  /// Unmodifiable.
  final List<RedFlagQuestion> redFlagQuestions;

  /// The advice for each level, shown unless the question answered "yes"
  /// has its own (D27). Has every level. Unmodifiable.
  final Map<RedFlagLevel, RedFlagAdvice> redFlagAdvice;

  /// Context and emphasis questions in data order. Unmodifiable.
  final List<IntakeQuestion> questions;

  /// The question whose answer is the session time limit (RE-4).
  late final IntakeQuestion sessionTimeQuestion;

  /// Whether the file, or any question in it, is still placeholder content.
  /// Such content must not reach users.
  bool get isPlaceholder =>
      status == ContentStatus.placeholder ||
      redFlagQuestions.any((q) => q.status == ContentStatus.placeholder) ||
      redFlagAdvice.values.any((a) => a.status == ContentStatus.placeholder) ||
      questions.any((q) => q.status == ContentStatus.placeholder);

  /// The red-flag question with [id], or null.
  RedFlagQuestion? redFlagQuestion(String id) {
    for (final q in redFlagQuestions) {
      if (q.id == id) return q;
    }
    return null;
  }

  /// The question with [id] (not a red-flag question), or null.
  IntakeQuestion? question(String id) {
    for (final q in questions) {
      if (q.id == id) return q;
    }
    return null;
  }

  /// The questions a user with [selectedRegions] must answer, in data order:
  /// every context question, the session time question, and the emphasis
  /// questions of the selected regions.
  List<IntakeQuestion> questionsFor(Set<String> selectedRegions) => [
    for (final q in questions)
      if (q.region == null || selectedRegions.contains(q.region)) q,
  ];
}

/// One completed intake (spec section 8): when it was answered, the selected
/// regions and the answers. The red-flag result is not stored here; it is
/// always derived from [redFlagAnswers] by the rule engine.
final class IntakeResponse {
  /// Throws [ArgumentError] unless one or two regions are selected (IQ-1).
  IntakeResponse({
    required this.answeredAt,
    required Set<String> regions,
    Map<String, bool> redFlagAnswers = const {},
    Map<String, String> answers = const {},
  }) : regions = Set.unmodifiable(regions),
       redFlagAnswers = Map.unmodifiable(redFlagAnswers),
       answers = Map.unmodifiable(answers) {
    if (this.regions.isEmpty || this.regions.length > maxRegions) {
      throw ArgumentError.value(
        regions,
        'regions',
        'Select one or two concern regions',
      );
    }
  }

  /// Reads what [toJson] wrote. Throws [FormatException] if [json] is
  /// malformed, or [ArgumentError] if it selects no region or too many.
  factory IntakeResponse.fromJson(Map<String, Object?> json) {
    const type = 'Intake response';
    Map<String, T> mapOf<T>(String key) => switch (json[key]) {
      final Map<String, Object?> m => {
        for (final MapEntry(:key, :value) in m.entries)
          key: value is T
              ? value
              : throw FormatException('$type: bad value in "$key"', json),
      },
      _ => throw FormatException('$type: "$key" must be a map', json),
    };
    return IntakeResponse(
      answeredAt: DateTime.fromMicrosecondsSinceEpoch(
        readInt(json, 'answeredAtUs', type),
      ),
      regions: readStrings(json, 'regions', type).toSet(),
      redFlagAnswers: mapOf<bool>('redFlagAnswers'),
      answers: mapOf<String>('answers'),
    );
  }

  /// For storage; [IntakeResponse.fromJson] reads it back, with
  /// [answeredAt] in local time.
  Map<String, Object?> toJson() => {
    'answeredAtUs': answeredAt.microsecondsSinceEpoch,
    'regions': [...regions]..sort(),
    'redFlagAnswers': redFlagAnswers,
    'answers': answers,
  };

  /// The most regions one intake may select (IQ-1).
  static const maxRegions = 2;

  final DateTime answeredAt;

  /// Selected region ids: one or two. Unmodifiable.
  final Set<String> regions;

  /// By red-flag question id: true is "yes". A question with no entry is
  /// unanswered, which also blocks the programme. Unmodifiable.
  final Map<String, bool> redFlagAnswers;

  /// Chosen option id by question id. Unmodifiable.
  final Map<String, String> answers;
}
