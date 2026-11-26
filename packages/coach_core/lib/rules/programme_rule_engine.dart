import 'intake.dart';
import 'programme.dart';
import 'programme_rule_table.dart';
import 'red_flag_gate.dart';

/// Builds a programme from intake answers and the rule table (RE-1).
///
/// Deterministic: the result depends only on the answers, the questionnaire
/// and the rule table. All content is data; the engine knows no exercise,
/// question or rule by name (RE-3).
///
/// How a programme is built:
/// 1. Red-flag check. A "yes" gives [ProfessionalAdvice]; an unanswered
///    red-flag question gives [IntakeIncomplete]. Nothing else runs (NF-7).
/// 2. The base programme of each selected region, in questionnaire order.
/// 3. Each emphasis rule whose condition matches, in table order.
///    Exercises without coaching data are left out of both steps (D16).
/// 4. Trimming to the stated session time (RE-4), least important first:
///    sets added by rules; then mobility and stretching exercises; then sets
///    down to each exercise's minimum; then strengthening exercises. The
///    first base exercise of each selected region that can be coached is
///    always kept.
final class ProgrammeRuleEngine {
  /// Throws [FormatException] if [table] and [questionnaire] do not fit
  /// together: unknown regions, questions or options; an emphasis question
  /// no rule uses (IQ-4); or a shortest session too short for the smallest
  /// programme.
  ProgrammeRuleEngine({
    required this.questionnaire,
    required this.table,
    Set<String>? coachableExerciseIds,
  }) : coachableExerciseIds = coachableExerciseIds == null
           ? null
           : Set.unmodifiable(coachableExerciseIds) {
    _checkConsistency();
  }

  final IntakeQuestionnaire questionnaire;
  final ProgrammeRuleTable table;

  /// The ids of the exercises that have coaching data (a rep or hold
  /// definition and form rules). A programme only offers these (D16); a
  /// catalogue exercise outside the set is never prescribed. Unmodifiable.
  ///
  /// Null applies no restriction. The app always passes the ids of its
  /// exercise files; null is for tests and tools that look at the rule table
  /// alone.
  final Set<String>? coachableExerciseIds;

  /// Whether [exerciseId] may be offered (D16).
  bool isCoachable(String exerciseId) =>
      coachableExerciseIds?.contains(exerciseId) ?? true;

  /// Whether any content is still a placeholder. Such content must not
  /// reach users; the app has to check this before showing intake (not yet
  /// built: see the Increment 2 UI work).
  bool get usesPlaceholderContent =>
      questionnaire.isPlaceholder || table.isPlaceholder;

  /// The outcome for [response]: professional advice, an unfinished intake,
  /// or a programme.
  ///
  /// Throws [ArgumentError] if [response] names a region, question or option
  /// the questionnaire does not have. That check runs after the red-flag
  /// check, so it can never turn a red-flag answer into anything else.
  ProgrammeResult generate(IntakeResponse response) => switch (screenRedFlags(
    questionnaire,
    response,
  )) {
    final RedFlagsRaised raised => ProfessionalAdvice._(raised),
    RedFlagsUnanswered(:final questionIds) => IntakeIncomplete._(questionIds),
    final RedFlagsCleared cleared => _afterClearance(cleared, response),
  };

  /// [programme] with at least [sets] sets of every exercise (D30), its
  /// time estimates recomputed; exercises the rules already gave more sets
  /// keep them. [reason] is added to each exercise whose sets went up
  /// (RE-2). Null if that would exceed the programme's session time (RE-4),
  /// or if an exercise is not in this rule table.
  Programme? withSetsPerExercise(
    Programme programme,
    int sets, {
    String? reason,
  }) {
    final exercises = <ProgrammeExercise>[];
    for (final e in programme.exercises) {
      final catalogue = table.exercises[e.exerciseId];
      if (catalogue == null) return null;
      final n = e.sets > sets ? e.sets : sets;
      exercises.add(
        ProgrammeExercise(
          exerciseId: e.exerciseId,
          name: e.name,
          region: e.region,
          block: e.block,
          sets: n,
          reps: e.reps,
          holdSeconds: e.holdSeconds,
          perSide: e.perSide,
          reasons: [...e.reasons, if (reason != null && n > e.sets) reason],
          estimatedSeconds: table.timing.secondsFor(catalogue, n),
        ),
      );
    }
    final result = Programme(
      ruleTableVersion: programme.ruleTableVersion,
      sessionSeconds: programme.sessionSeconds,
      exercises: exercises,
      omittedForTime: programme.omittedForTime,
      omittedWithoutCoaching: programme.omittedWithoutCoaching,
    );
    return result.estimatedSeconds > result.sessionSeconds ? null : result;
  }

  ProgrammeResult _afterClearance(
    RedFlagsCleared clearance,
    IntakeResponse response,
  ) {
    _checkAnswers(response);
    final unanswered = [
      for (final q in questionnaire.questionsFor(response.regions))
        if (!response.answers.containsKey(q.id)) q.id,
    ];
    if (unanswered.isNotEmpty) return IntakeIncomplete._(unanswered);
    return ProgrammeGenerated._(_build(response));
  }

  void _checkAnswers(IntakeResponse response) {
    final regionIds = {for (final r in questionnaire.regions) r.id};
    for (final region in response.regions) {
      if (!regionIds.contains(region)) {
        throw ArgumentError.value(region, 'regions', 'Unknown region');
      }
    }
    final redFlagIds = {for (final q in questionnaire.redFlagQuestions) q.id};
    for (final id in response.redFlagAnswers.keys) {
      if (!redFlagIds.contains(id)) {
        throw ArgumentError.value(id, 'redFlagAnswers', 'Unknown question');
      }
    }
    for (final MapEntry(key: id, value: optionId) in response.answers.entries) {
      final question = questionnaire.question(id);
      if (question == null) {
        throw ArgumentError.value(id, 'answers', 'Unknown question');
      }
      if (question.option(optionId) == null) {
        throw ArgumentError.value(
          optionId,
          'answers',
          'Unknown option for $id',
        );
      }
    }
  }

  Programme _build(IntakeResponse response) {
    final timing = table.timing;
    final regions = _inOrder(response.regions);
    // Emphasis answers only count for selected regions.
    final answers = {
      for (final q in questionnaire.questionsFor(response.regions))
        q.id: response.answers[q.id]!,
    };
    final timeQuestion = questionnaire.sessionTimeQuestion;
    final budget =
        timeQuestion.option(answers[timeQuestion.id]!)!.minutes! * 60;

    final lines = <_Line>[];
    // Chosen by the rules but without coaching data (D16), without repeats.
    final notCoachable = <String>{};
    for (final region in regions) {
      var anchored = false;
      for (final entry in table.basePrograms[region]!) {
        if (!isCoachable(entry.exerciseId)) {
          notCoachable.add(entry.exerciseId);
          continue;
        }
        lines.add(
          _Line(
            table.exercises[entry.exerciseId]!,
            entry.reason,
            anchor: !anchored,
          ),
        );
        anchored = true;
      }
    }

    for (final rule in table.rules) {
      if (!rule.when.matches(answers)) continue;
      for (final action in rule.actions) {
        switch (action) {
          case AddExercise(:final exerciseId):
            final exercise = table.exercises[exerciseId]!;
            final region = exercise.region;
            if (region != null && !regions.contains(region)) continue;
            if (!isCoachable(exerciseId)) {
              notCoachable.add(exerciseId);
              continue;
            }
            final existing = lines
                .where((l) => l.exercise.id == exerciseId)
                .firstOrNull;
            if (existing == null) {
              lines.add(_Line(exercise, rule.reason));
            } else {
              existing.extras.add(_Extra(0, rule.reason));
            }
          case AddSets(:final region, :final block, :final sets):
            for (final line in lines) {
              if (line.exercise.region == region &&
                  line.exercise.block == block) {
                line.extras.add(_Extra(sets, rule.reason));
              }
            }
        }
      }
    }

    int total() =>
        lines.fold(0, (sum, l) => sum + timing.secondsFor(l.exercise, l.sets));
    bool over() => total() > budget;
    final omitted = <String>[];

    // 1. Take back sets that rules added, last first.
    for (final line in lines.reversed) {
      while (over() && line.extras.any((e) => e.sets > 0)) {
        line.extras.removeAt(line.extras.lastIndexWhere((e) => e.sets > 0));
      }
    }
    // 2. Leave out supplementary exercises, last first.
    for (final line in lines.reversed.toList()) {
      if (over() && !line.anchor && !line.exercise.block.isCore) {
        lines.remove(line);
        omitted.add(line.exercise.id);
      }
    }
    // 3. Cut one set at a time, from the last exercise back, down to each
    //    exercise's minimum.
    var cut = true;
    while (over() && cut) {
      cut = false;
      for (final line in lines.reversed) {
        if (over() && line.baseSets > line.exercise.dosage.minSets) {
          line.baseSets--;
          cut = true;
        }
      }
    }
    // 4. Leave out strengthening exercises, last first.
    for (final line in lines.reversed.toList()) {
      if (over() && !line.anchor) {
        lines.remove(line);
        omitted.add(line.exercise.id);
      }
    }
    if (over()) {
      // The constructor checked that the anchors fit the shortest session.
      throw StateError('Programme cannot fit $budget seconds');
    }

    return Programme(
      ruleTableVersion: table.version,
      sessionSeconds: budget,
      omittedForTime: omitted,
      omittedWithoutCoaching: notCoachable.toList(),
      exercises: [
        for (final line in lines)
          ProgrammeExercise(
            exerciseId: line.exercise.id,
            name: line.exercise.name,
            region: line.exercise.region,
            block: line.exercise.block,
            sets: line.sets,
            reps: line.exercise.dosage.reps,
            holdSeconds: line.exercise.dosage.holdSeconds,
            perSide: line.exercise.dosage.perSide,
            reasons: line.reasons,
            estimatedSeconds: timing.secondsFor(line.exercise, line.sets),
          ),
      ],
    );
  }

  /// [selected] in questionnaire order, so the order the user tapped the
  /// regions in cannot change the programme (RE-1).
  List<String> _inOrder(Set<String> selected) => [
    for (final r in questionnaire.regions)
      if (selected.contains(r.id)) r.id,
  ];

  void _checkConsistency() {
    const type = 'programme rules';
    final regionIds = {for (final r in questionnaire.regions) r.id};
    for (final region in regionIds) {
      if (!table.basePrograms.containsKey(region)) {
        throw FormatException('$type: no base programme for "$region"');
      }
    }
    for (final region in table.basePrograms.keys) {
      if (!regionIds.contains(region)) {
        throw FormatException('$type: base programme for unknown "$region"');
      }
    }
    for (final e in table.exercises.values) {
      if (e.region case final r? when !regionIds.contains(r)) {
        throw FormatException('$type: exercise "${e.id}" in unknown "$r"');
      }
    }
    final usedQuestions = <String>{};
    for (final rule in table.rules) {
      // Red-flag questions are not in `questions`, so no rule can read one.
      final question = questionnaire.question(rule.when.questionId);
      if (question == null) {
        throw FormatException(
          '$type: rule "${rule.id}" reads unknown question '
          '"${rule.when.questionId}"',
        );
      }
      usedQuestions.add(question.id);
      for (final optionId in rule.when.anyOf) {
        if (question.option(optionId) == null) {
          throw FormatException(
            '$type: rule "${rule.id}" reads unknown option "$optionId"',
          );
        }
      }
      for (final action in rule.actions) {
        if (action is AddSets && !regionIds.contains(action.region)) {
          throw FormatException(
            '$type: rule "${rule.id}" adds sets in unknown '
            '"${action.region}"',
          );
        }
      }
    }
    for (final q in questionnaire.questions) {
      if (q.kind == QuestionKind.emphasis && !usedQuestions.contains(q.id)) {
        throw FormatException(
          '$type: no rule uses emphasis question "${q.id}" (IQ-4)',
        );
      }
    }

    // The smallest programme for any selection must fit the shortest
    // session, or trimming could not honour RE-4.
    final shortest =
        questionnaire.sessionTimeQuestion.options
            .map((o) => o.minutes!)
            .reduce((a, b) => a < b ? a : b) *
        60;
    // A region whose base programme has nothing coachable has no anchor.
    final anchorSeconds = [
      for (final region in regionIds)
        for (final entry
            in table.basePrograms[region]!
                .where((b) => isCoachable(b.exerciseId))
                .take(1))
          () {
            final e = table.exercises[entry.exerciseId]!;
            return table.timing.secondsFor(e, e.dosage.minSets);
          }(),
    ]..sort();
    final largest = anchorSeconds.reversed
        .take(IntakeResponse.maxRegions)
        .fold(0, (sum, s) => sum + s);
    if (largest > shortest) {
      throw FormatException(
        '$type: the smallest programme (${largest}s) does not fit the '
        'shortest session (${shortest}s)',
      );
    }
  }
}

/// What the rule engine returns for an intake. Only [ProgrammeGenerated]
/// carries a programme.
///
/// The constructors are private to this library, so only
/// [ProgrammeRuleEngine.generate] can create a result, and it creates a
/// [ProgrammeGenerated] only after the red-flag check has passed (NF-7).
sealed class ProgrammeResult {
  const ProgrammeResult._();
}

/// A red-flag question was answered "yes": the user is shown the advice for
/// the most urgent level answered "yes", and there is no programme (IQ-2,
/// NF-7, D27).
final class ProfessionalAdvice extends ProgrammeResult {
  ProfessionalAdvice._(RedFlagsRaised raised)
    : redFlagQuestionIds = raised.questionIds,
      level = raised.level,
      advice = raised.advice,
      super._();

  /// The questions answered "yes". Never empty.
  final List<String> redFlagQuestionIds;

  /// The most urgent level among [redFlagQuestionIds].
  final RedFlagLevel level;

  /// The advice to show for [level]; see [RedFlagsRaised.advice].
  final RedFlagAdvice advice;
}

/// The intake is not finished, so there is no programme yet. Unanswered
/// red-flag questions always land here (NF-7).
final class IntakeIncomplete extends ProgrammeResult {
  IntakeIncomplete._(List<String> unansweredQuestionIds)
    : unansweredQuestionIds = List.unmodifiable(unansweredQuestionIds),
      super._();

  /// Question ids still to answer, in questionnaire order. Never empty.
  final List<String> unansweredQuestionIds;
}

/// The intake passed the red-flag check and a programme was built.
final class ProgrammeGenerated extends ProgrammeResult {
  ProgrammeGenerated._(this.programme) : super._();

  final Programme programme;
}

/// One exercise while the programme is being built.
class _Line {
  _Line(this.exercise, this.ownReason, {this.anchor = false})
    : baseSets = exercise.dosage.sets;

  final CatalogueExercise exercise;
  final String ownReason;

  /// The first base exercise of a region: never left out.
  final bool anchor;

  int baseSets;

  /// Reasons and sets added by rules, in rule order.
  final List<_Extra> extras = [];

  int get sets => baseSets + extras.fold(0, (sum, e) => sum + e.sets);

  /// Without repeats, in the order they were added.
  List<String> get reasons =>
      <String>{ownReason, ...extras.map((e) => e.reason)}.toList();
}

class _Extra {
  _Extra(this.sets, this.reason);

  final int sets;
  final String reason;
}
