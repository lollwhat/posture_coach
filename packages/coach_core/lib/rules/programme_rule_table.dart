import '../coaching/json_read.dart';
import 'content_status.dart';

/// A building block: the category of an exercise within a region (spec 7).
enum ExerciseBlock {
  strengthening,
  mobility,
  stretching;

  /// Strengthening is the core block; mobility and stretching supplement it
  /// and are the first to go when time is short (spec 7, RE-4).
  bool get isCore => this == strengthening;

  /// Throws [FormatException] for an unknown name.
  static ExerciseBlock fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown exercise block "$name"'));
}

/// How much of an exercise a programme prescribes: sets of reps, or sets of
/// timed holds.
final class Dosage {
  Dosage({
    required this.sets,
    required this.minSets,
    this.reps,
    this.holdSeconds,
    this.perSide = false,
  }) {
    if (minSets < 1 || sets < minSets) {
      throw const FormatException('Dosage: needs 1 <= minSets <= sets');
    }
    if ((reps == null) == (holdSeconds == null)) {
      throw const FormatException(
        'Dosage: give either "reps" or "holdSeconds"',
      );
    }
    if ((reps ?? holdSeconds)! <= 0) {
      throw const FormatException(
        'Dosage: reps or holdSeconds must be above zero',
      );
    }
  }

  factory Dosage.fromJson(Map<String, Object?> json) => Dosage(
    sets: readInt(json, 'sets', 'Dosage'),
    minSets: readInt(json, 'minSets', 'Dosage'),
    reps: readOptionalInt(json, 'reps', 'Dosage'),
    holdSeconds: readOptionalInt(json, 'holdSeconds', 'Dosage'),
    perSide: switch (json['perSide']) {
      null => false,
      final bool b => b,
      _ => throw const FormatException('Dosage: "perSide" must be true/false'),
    },
  );

  /// Sets in the base programme.
  final int sets;

  /// The fewest sets the engine may trim to when time is short (RE-4).
  final int minSets;

  /// Reps per set; null for a hold.
  final int? reps;

  /// Seconds per hold; null for a rep exercise.
  final int? holdSeconds;

  /// Whether each set is done once on each side.
  final bool perSide;
}

/// One exercise the rule engine can put in a programme. Its coaching data
/// (rep detection, form rules) lives separately in the exercise files, under
/// the same id.
final class CatalogueExercise {
  CatalogueExercise({
    required this.id,
    required this.name,
    required this.block,
    required this.dosage,
    required this.status,
    required this.source,
    this.region,
  }) {
    checkId(id, 'Exercise');
  }

  factory CatalogueExercise.fromJson(Map<String, Object?> json) =>
      CatalogueExercise(
        id: readString(json, 'id', 'Exercise'),
        name: readText(json, 'name', 'Exercise'),
        region: switch (json['region']) {
          null => null,
          final String s => s,
          _ => throw const FormatException(
            'Exercise: "region" must be a string or null',
          ),
        },
        block: ExerciseBlock.fromName(readString(json, 'block', 'Exercise')),
        dosage: Dosage.fromJson(readMap(json, 'dosage', 'Exercise')),
        status: ContentStatus.fromName(readString(json, 'status', 'Exercise')),
        source: readText(json, 'source', 'Exercise'),
      );

  final String id;

  /// Shown to the user.
  final String name;

  /// The concern region it belongs to, or null for a general exercise that
  /// fits any selection.
  final String? region;

  final ExerciseBlock block;
  final Dosage dosage;

  /// Review status of the block and dosage.
  final ContentStatus status;

  /// Where the dosage came from, or the `TODO(content)` note.
  final String source;
}

/// Engineering estimates used to keep a programme inside the stated session
/// time (RE-4). They estimate duration only; they are not prescriptions.
final class TimingEstimates {
  TimingEstimates({
    required this.secondsPerRep,
    required this.restSecondsBetweenSets,
    required this.setupSecondsPerExercise,
    required this.status,
    required this.source,
  }) {
    if (secondsPerRep <= 0 ||
        restSecondsBetweenSets < 0 ||
        setupSecondsPerExercise < 0) {
      throw const FormatException('timing: values must not be negative');
    }
  }

  factory TimingEstimates.fromJson(
    Map<String, Object?> json,
  ) => TimingEstimates(
    secondsPerRep: readInt(json, 'secondsPerRep', 'timing'),
    restSecondsBetweenSets: readInt(json, 'restSecondsBetweenSets', 'timing'),
    setupSecondsPerExercise: readInt(json, 'setupSecondsPerExercise', 'timing'),
    status: ContentStatus.fromName(readString(json, 'status', 'timing')),
    source: readText(json, 'source', 'timing'),
  );

  final int secondsPerRep;
  final int restSecondsBetweenSets;

  /// Camera placement and getting into position (PP-1).
  final int setupSecondsPerExercise;
  final ContentStatus status;
  final String source;

  /// Estimated seconds for [sets] sets of [exercise], including setup and
  /// the rests between sets.
  int secondsFor(CatalogueExercise exercise, int sets) {
    final d = exercise.dosage;
    final perSet =
        (d.reps != null ? d.reps! * secondsPerRep : d.holdSeconds!) *
        (d.perSide ? 2 : 1);
    return setupSecondsPerExercise +
        sets * perSet +
        (sets - 1) * restSecondsBetweenSets;
  }
}

/// One exercise of a region's base programme, with the reason shown for it.
final class BaseEntry {
  BaseEntry({required this.exerciseId, required this.reason});

  factory BaseEntry.fromJson(Map<String, Object?> json) => BaseEntry(
    exerciseId: readString(json, 'exercise', 'Base programme'),
    reason: readText(json, 'reason', 'Base programme'),
  );

  final String exerciseId;

  /// Plain words, referring to what the user said (RE-2, NF-6).
  final String reason;
}

/// When a rule applies: the user picked one of [anyOf] for [questionId].
final class RuleCondition {
  RuleCondition({required this.questionId, required Set<String> anyOf})
    : anyOf = Set.unmodifiable(anyOf) {
    if (this.anyOf.isEmpty) {
      throw FormatException('Rule condition on $questionId: empty "anyOf"');
    }
  }

  factory RuleCondition.fromJson(Map<String, Object?> json) => RuleCondition(
    questionId: readString(json, 'question', 'Rule condition'),
    anyOf: readStrings(json, 'anyOf', 'Rule condition').toSet(),
  );

  final String questionId;

  /// Option ids. Unmodifiable.
  final Set<String> anyOf;

  bool matches(Map<String, String> answers) =>
      anyOf.contains(answers[questionId]);
}

/// What a rule does to the programme. The kinds are fixed in code; rules
/// combine them in data (RE-3).
sealed class RuleAction {
  const RuleAction();

  /// Throws [FormatException] for an unknown `action`.
  factory RuleAction.fromJson(Map<String, Object?> json) => switch (readString(
    json,
    'action',
    'Rule action',
  )) {
    'addExercise' => AddExercise(readString(json, 'exercise', 'Rule action')),
    'addSets' => AddSets(
      region: readString(json, 'region', 'Rule action'),
      block: ExerciseBlock.fromName(readString(json, 'block', 'Rule action')),
      sets: readInt(json, 'sets', 'Rule action'),
    ),
    final other => throw FormatException('Unknown rule action "$other"'),
  };
}

/// Adds an exercise at its base dosage, if its region is selected (or it is
/// general). If it is already in the programme, only the reason is added.
final class AddExercise extends RuleAction {
  const AddExercise(this.exerciseId);

  final String exerciseId;
}

/// Adds [sets] sets to every exercise of [block] in [region] that is in the
/// programme when the rule runs.
final class AddSets extends RuleAction {
  AddSets({required this.region, required this.block, required this.sets}) {
    if (sets < 1) {
      throw const FormatException('Rule action addSets: "sets" must be >= 1');
    }
  }

  final String region;
  final ExerciseBlock block;
  final int sets;
}

/// One emphasis rule: if the user gave a certain answer, change the
/// programme and say why (IQ-4, RE-2).
final class EmphasisRule {
  EmphasisRule({
    required this.id,
    required this.when,
    required List<RuleAction> actions,
    required this.reason,
    required this.status,
    required this.source,
  }) : actions = List.unmodifiable(actions) {
    checkId(id, 'Rule');
    if (this.actions.isEmpty) {
      throw FormatException('Rule $id: needs at least one action');
    }
  }

  factory EmphasisRule.fromJson(Map<String, Object?> json) => EmphasisRule(
    id: readString(json, 'id', 'Rule'),
    when: RuleCondition.fromJson(readMap(json, 'when', 'Rule')),
    actions: [
      for (final a in readMaps(json, 'then', 'Rule')) RuleAction.fromJson(a),
    ],
    reason: readText(json, 'reason', 'Rule'),
    status: ContentStatus.fromName(readString(json, 'status', 'Rule')),
    source: readText(json, 'source', 'Rule'),
  );

  final String id;
  final RuleCondition when;

  /// Applied in order. Unmodifiable.
  final List<RuleAction> actions;

  /// Plain words, referring to what the user said (RE-2, NF-6). Attached to
  /// every exercise the rule adds or changes.
  final String reason;

  final ContentStatus status;

  /// Literature reference or physiotherapist review, or the `TODO(content)`
  /// note.
  final String source;
}

/// The programme rule table, loaded from one JSON file (RE-3): the exercise
/// catalogue, each region's base programme and the emphasis rules, under one
/// version (RE-5).
final class ProgrammeRuleTable {
  ProgrammeRuleTable({
    required this.version,
    required this.status,
    required this.timing,
    required List<CatalogueExercise> exercises,
    required Map<String, List<BaseEntry>> basePrograms,
    required List<EmphasisRule> rules,
  }) : exercises = Map.unmodifiable({for (final e in exercises) e.id: e}),
       basePrograms = Map.unmodifiable({
         for (final MapEntry(:key, :value) in basePrograms.entries)
           key: List<BaseEntry>.unmodifiable(value),
       }),
       rules = List.unmodifiable(rules) {
    if (version.isEmpty) {
      throw const FormatException('programme rules: empty version');
    }
    if (this.exercises.length != exercises.length) {
      throw const FormatException('programme rules: an exercise id repeats');
    }
    for (final MapEntry(key: region, value: entries)
        in this.basePrograms.entries) {
      if (entries.isEmpty) {
        throw FormatException('programme rules: base "$region" is empty');
      }
      final seen = <String>{};
      for (final entry in entries) {
        final exercise = _known(entry.exerciseId, 'base "$region"');
        if (exercise.region != region) {
          throw FormatException(
            'programme rules: base "$region" lists "${exercise.id}", '
            'which belongs to another region',
          );
        }
        if (!seen.add(exercise.id)) {
          throw FormatException(
            'programme rules: base "$region" repeats "${exercise.id}"',
          );
        }
      }
    }
    final ruleIds = <String>{};
    for (final rule in this.rules) {
      if (!ruleIds.add(rule.id)) {
        throw FormatException('programme rules: rule "${rule.id}" repeats');
      }
      for (final action in rule.actions) {
        if (action is AddExercise) {
          _known(action.exerciseId, 'rule "${rule.id}"');
        }
      }
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory ProgrammeRuleTable.fromJson(Map<String, Object?> json) {
    const type = 'programme rules';
    return ProgrammeRuleTable(
      version: readString(json, 'ruleTableVersion', type),
      status: ContentStatus.fromName(readString(json, 'status', type)),
      timing: TimingEstimates.fromJson(readMap(json, 'timing', type)),
      exercises: [
        for (final e in readMaps(json, 'exercises', type))
          CatalogueExercise.fromJson(e),
      ],
      basePrograms: {
        for (final region in readMap(json, 'basePrograms', type).keys)
          region: [
            for (final b in readMaps(
              readMap(json, 'basePrograms', type),
              region,
              type,
            ))
              BaseEntry.fromJson(b),
          ],
      },
      rules: [
        for (final r in readMaps(json, 'rules', type)) EmphasisRule.fromJson(r),
      ],
    );
  }

  /// Parses the rule-table file. Throws [FormatException] if malformed.
  factory ProgrammeRuleTable.parse(String source) =>
      ProgrammeRuleTable.fromJson(decodeJsonMap(source, 'programme rules'));

  /// The rule-table version, recorded in every programme (RE-5).
  final String version;

  /// The file's own status. See [isPlaceholder].
  final ContentStatus status;

  final TimingEstimates timing;

  /// The catalogue by exercise id. Unmodifiable.
  final Map<String, CatalogueExercise> exercises;

  /// Each region's base programme, in programme order. Unmodifiable.
  final Map<String, List<BaseEntry>> basePrograms;

  /// Applied in data order. Unmodifiable.
  final List<EmphasisRule> rules;

  /// Whether the file, or anything in it, is still placeholder content. Such
  /// content must not reach users.
  bool get isPlaceholder =>
      status == ContentStatus.placeholder ||
      timing.status == ContentStatus.placeholder ||
      exercises.values.any((e) => e.status == ContentStatus.placeholder) ||
      rules.any((r) => r.status == ContentStatus.placeholder);

  CatalogueExercise _known(String id, String where) =>
      exercises[id] ??
      (throw FormatException('programme rules: $where names unknown "$id"'));
}
