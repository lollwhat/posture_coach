import '../fixtures/recording_script.dart';
import '../pose/joint.dart';
import 'form_rule.dart';
import 'json_read.dart';
import 'learn_notes.dart';
import 'measurement.dart';
import 'movement.dart';

/// One exercise's coaching data: camera view, rep or hold detection, form
/// rules and cue texts (D12). Loaded from one JSON file per exercise (RE-3).
final class ExerciseDefinition {
  ExerciseDefinition({
    required this.id,
    required this.cameraView,
    required this.movement,
    String? name,
    SetupGuide? setup,
    List<FormRule> rules = const [],
    Map<String, String> cues = const {},
    Map<String, String> historyLabels = const {},
    this.learn,
    List<Side>? coachedSides,
  }) : name = name ?? id,
       declaresCoachedSides = coachedSides != null,
       coachedSides = List.unmodifiable(coachedSides ?? const [Side.left]),
       setup = setup ?? SetupGuide(),
       rules = List.unmodifiable(rules),
       cues = Map.unmodifiable(cues),
       historyLabels = Map.unmodifiable(historyLabels) {
    if (!_idPattern.hasMatch(id)) {
      throw FormatException('Exercise: "id" must be snake_case', id);
    }
    for (final ruleId in this.historyLabels.keys) {
      if (!this.rules.any((r) => r.id == ruleId)) {
        throw FormatException(
          'Exercise $id: history label for unknown rule "$ruleId"',
        );
      }
    }
    for (final m in learn?.mistakes ?? const <LearnMistake>[]) {
      // Whether the rule is enabled is checked where the note is shown
      // (HomeContent), so variants with a rule switched off still parse.
      if (!this.rules.any((r) => r.id == m.ruleId)) {
        throw FormatException(
          'Exercise $id: learn note for unknown rule "${m.ruleId}"',
        );
      }
    }
    final front = cameraView == CameraView.front;
    if (front && this.setup.usesNearOrFar) {
      throw FormatException(
        'Exercise $id: setup uses near or far in a front view',
      );
    }
    if (front && this.setup.nearSide != null) {
      throw FormatException(
        'Exercise $id: a front view has no side facing the camera',
      );
    }
    if (front && movement.driver.usesNearOrFar) {
      throw FormatException(
        'Exercise $id: a front view has no near or far side',
      );
    }
    // R6: the left side first, then optionally the right (D53).
    if (!const [
      [Side.left],
      [Side.left, Side.right],
    ].any((c) => _sameSides(c, this.coachedSides))) {
      throw FormatException(
        'Exercise $id: "coachedSides" must be ["left"] or ["left", "right"]',
      );
    }
    if (this.setup.nearSide case final near?
        when declaresCoachedSides && near != this.coachedSides.first) {
      throw FormatException(
        'Exercise $id: the near side must be the first coached side',
      );
    }
    if (!declaresCoachedSides &&
        (movement.driver.usesCoachedSide ||
            this.rules.any((r) => r.usesCoachedSide))) {
      throw FormatException(
        'Exercise $id: reads the coached side but has no "coachedSides"',
      );
    }
    final ids = <String>{};
    for (final r in this.rules) {
      if (!ids.add(r.id)) {
        throw FormatException('Exercise $id: rule "${r.id}" repeats');
      }
      for (final cue in r.cueIds) {
        if (!this.cues.containsKey(cue)) {
          throw FormatException(
            'Exercise $id: rule "${r.id}" has no text for cue "$cue"',
          );
        }
      }
      if (movement is HoldDefinition && r.enabled && r.coolDown == null) {
        throw FormatException(
          'Exercise $id: rule "${r.id}" needs a cool-down: hold cues are '
          'timed (FC-5, D34)',
        );
      }
      if (front && r.usesNearOrFar) {
        throw FormatException(
          'Exercise $id: rule "${r.id}" uses near or far in a front view',
        );
      }
      if (movement is HoldDefinition && r.evaluation != RuleEvaluation.frame) {
        throw FormatException(
          'Exercise $id: rule "${r.id}" is per rep, but this is a hold',
        );
      }
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory ExerciseDefinition.fromJson(Map<String, Object?> json) {
    final cues = switch (json['cues']) {
      null => const <String, String>{},
      final Map<String, Object?> m => {
        for (final MapEntry(:key, :value) in m.entries)
          key: switch (value) {
            final String s when s.isNotEmpty => s,
            _ => throw FormatException('Exercise: cue "$key" must be text'),
          },
      },
      _ => throw const FormatException('Exercise: "cues" must be a map'),
    };
    final historyLabels = switch (json['historyLabels']) {
      null => const <String, String>{},
      final Map<String, Object?> m => {
        for (final MapEntry(:key, :value) in m.entries)
          key: switch (value) {
            final String s when s.isNotEmpty => s,
            _ => throw FormatException(
              'Exercise: history label "$key" must be text',
            ),
          },
      },
      _ => throw const FormatException(
        'Exercise: "historyLabels" must be a map',
      ),
    };
    return ExerciseDefinition(
      id: readString(json, 'id', 'Exercise'),
      cameraView: CameraView.fromName(
        readString(json, 'cameraView', 'Exercise'),
      ),
      movement: MovementDefinition.fromJson(
        readMap(json, 'movement', 'Exercise'),
      ),
      name: switch (json['name']) {
        null => null,
        final String s when s.isNotEmpty => s,
        _ => throw const FormatException('Exercise: "name" must be text'),
      },
      setup: switch (json['setup']) {
        null => null,
        final Map<String, Object?> m => SetupGuide.fromJson(m),
        _ => throw const FormatException('Exercise: "setup" must be a map'),
      },
      rules: [
        if (json.containsKey('rules'))
          for (final r in readList(json, 'rules', 'Exercise'))
            switch (r) {
              final Map<String, Object?> m => FormRule.fromJson(m),
              _ => throw const FormatException('Exercise: rules must be maps'),
            },
      ],
      cues: cues,
      historyLabels: historyLabels,
      learn: switch (json['learn']) {
        null => null,
        final Map<String, Object?> m => LearnNotes.fromJson(m),
        _ => throw const FormatException('Exercise: "learn" must be a map'),
      },
      coachedSides: json.containsKey('coachedSides')
          ? [
              for (final s in readList(json, 'coachedSides', 'Exercise'))
                switch (s) {
                  final String name => Side.fromName(name),
                  _ => throw const FormatException(
                    'Exercise: "coachedSides" must be side names',
                  ),
                },
            ]
          : null,
    );
  }

  static bool _sameSides(List<Side> a, List<Side> b) =>
      a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);

  /// Stable identifier, e.g. `wall_slide`; matches the file name.
  final String id;

  /// Display name, e.g. "Wall slide"; the [id] when the data gives none.
  final String name;

  /// The camera view the exercise is coached from (PP-1).
  final CameraView cameraView;

  /// Placement and starting-position guidance shown before coaching (PP-1).
  final SetupGuide setup;

  final MovementDefinition movement;

  /// Form rules in data order, including disabled ones.
  final List<FormRule> rules;

  /// Cue texts by cue id.
  final Map<String, String> cues;

  /// Short labels for the history list, by rule id (HE-1). A rule without
  /// one shows [fallbackHistoryLabel] in history.
  final Map<String, String> historyLabels;

  /// The exercise's learn note (D42, HE-2), or null when the data has none.
  /// Every exercise on the home screen must have one ([HomeContent]).
  final LearnNotes? learn;

  /// For a per-side exercise (the catalogue's `perSide`), the sides the
  /// camera coaches, in order (R6, D53): `[left]`, with the right side
  /// self-paced (D29), unless the file says `"coachedSides": ["left",
  /// "right"]`. In a side view the person turns round for the right side,
  /// so the coached side is always the near side. Unmodifiable.
  final List<Side> coachedSides;

  /// Whether the file names [coachedSides]; only then may it read the
  /// coached or uncoached side ([SideSelector.coached]).
  final bool declaresCoachedSides;

  /// Whether a session needs a near side from setup.
  bool get needsNearSide => cameraView == CameraView.side;

  /// Whether a front-view session needs the side being coached: the driver
  /// or a rule reads it. A side view's coached side is its near side.
  bool get needsCoachedSide =>
      cameraView == CameraView.front &&
      (movement.driver.usesCoachedSide || rules.any((r) => r.usesCoachedSide));

  /// The joints that must be measurable before coaching starts (PP-2) and
  /// while it runs (PP-5): everything the driver reads, everything the form
  /// rules read (except rules that cannot be measured in this view), and
  /// what the view itself needs: both shoulders in a front view (the
  /// body-size reference), and both shoulders and hips in a side view (the
  /// plausibility check and the body-size reference).
  ///
  /// Rules without a threshold yet are included, so that setting a threshold
  /// later does not change what "in frame" means.
  Set<Joint> requiredJoints(MeasureContext context) => {
    ...movement.driver.joints(context),
    for (final r in rules)
      if (r.status != ThresholdStatus.notMeasurableInView)
        ...r.measurement.joints(context),
    Joint.leftShoulder,
    Joint.rightShoulder,
    if (cameraView == CameraView.side) ...[Joint.leftHip, Joint.rightHip],
  };

  static final _idPattern = RegExp(r'^[a-z][a-z0-9_]*$');
}

/// What the person is told before an exercise starts (PP-1): where the
/// phone goes, which side faces it and, for split stances, which foot leads
/// (D15). Text is data, like cue text.
final class SetupGuide {
  SetupGuide({this.leadingFoot, this.nearSide, List<String> steps = const []})
    : steps = List.unmodifiable(steps) {
    if (leadingFoot != null &&
        leadingFoot != SideSelector.near &&
        leadingFoot != SideSelector.far) {
      throw FormatException(
        'setup: "leadingFoot" must be near or far, was ${leadingFoot!.name}',
      );
    }
    if (steps.any((s) => s.isEmpty)) {
      throw const FormatException('setup: steps must not be empty text');
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory SetupGuide.fromJson(Map<String, Object?> json) => SetupGuide(
    leadingFoot: switch (json['leadingFoot']) {
      null => null,
      final String s => SideSelector.fromName(s),
      _ => throw const FormatException('setup: "leadingFoot" must be a name'),
    },
    nearSide: switch (json['nearSide']) {
      null => null,
      final String s => Side.fromName(s),
      _ => throw const FormatException('setup: "nearSide" must be a name'),
    },
    steps: [
      for (final s in readList(json, 'steps', 'setup'))
        switch (s) {
          final String t => t,
          _ => throw const FormatException('setup: steps must be text'),
        },
    ],
  );

  /// Which foot is in front in a split stance, relative to the camera:
  /// [SideSelector.near] or [SideSelector.far]. `null` when the feet are
  /// level.
  final SideSelector? leadingFoot;

  /// The side that faces the camera when the exercise is coached from an
  /// exercise screen (side views only). The rep levels and form rules were
  /// derived with this side nearest the camera, so it is the one side the
  /// app supports (D15). `null` for a front view.
  final Side? nearSide;

  /// Instructions in order. `{near}` and `{far}` stand for the side facing
  /// the camera and the other one; see [stepsFor].
  final List<String> steps;

  /// Whether the guide refers to near or far sides, which only a side view
  /// has.
  bool get usesNearOrFar =>
      leadingFoot != null ||
      steps.any((s) => s.contains('{near}') || s.contains('{far}'));

  /// The leading foot as an anatomical side, given the side that faces the
  /// camera.
  Side? leadingFootFor(Side nearSide) => switch (leadingFoot) {
    null => null,
    SideSelector.near => nearSide,
    _ => nearSide.other,
  };

  /// [steps] with `{near}` and `{far}` replaced by "left" or "right".
  /// [nearSide] is required when the guide [usesNearOrFar].
  List<String> stepsFor(Side? nearSide) {
    if (!usesNearOrFar) return steps;
    if (nearSide == null) {
      throw ArgumentError.notNull('nearSide');
    }
    return [
      for (final s in steps)
        s
            .replaceAll('{near}', nearSide.name)
            .replaceAll('{far}', nearSide.other.name),
    ];
  }
}

/// All exercise data shipped together under one rule-table version (RE-5).
///
/// The index file names the version and lists one file per exercise:
/// `{"ruleTableVersion": "0.1.0", "exercises": ["wall_slide.json", ...]}`.
final class ExerciseTable {
  ExerciseTable({
    required this.version,
    required Map<String, ExerciseDefinition> exercises,
  }) : exercises = Map.unmodifiable(exercises);

  /// Parses the index [indexSource] and each exercise file it lists, read
  /// through [readFile] (asset bundle in the app, `dart:io` in tests).
  ///
  /// Throws [FormatException] if anything is malformed, an id repeats, or an
  /// exercise id does not match its file name.
  static Future<ExerciseTable> load(
    String indexSource,
    Future<String> Function(String fileName) readFile,
  ) async {
    final index = decodeJsonMap(indexSource, 'rule table index');
    final version = readString(index, 'ruleTableVersion', 'rule table index');
    if (version.isEmpty) {
      throw const FormatException('rule table index: empty version');
    }
    final files = switch (index['exercises']) {
      final List<Object?> l => [
        for (final f in l)
          switch (f) {
            final String s => s,
            _ => throw const FormatException(
              'rule table index: "exercises" must hold file names',
            ),
          },
      ],
      _ => throw const FormatException(
        'rule table index: "exercises" must be a list',
      ),
    };
    final exercises = <String, ExerciseDefinition>{};
    for (final file in files) {
      final ExerciseDefinition e;
      try {
        e = ExerciseDefinition.fromJson(
          decodeJsonMap(await readFile(file), file),
        );
      } on FormatException catch (err) {
        throw FormatException('$file: ${err.message}');
      }
      if ('${e.id}.json' != file) {
        throw FormatException('$file: id "${e.id}" does not match file name');
      }
      if (exercises.containsKey(e.id)) {
        throw FormatException('rule table index: "${e.id}" listed twice');
      }
      exercises[e.id] = e;
    }
    return ExerciseTable(version: version, exercises: exercises);
  }

  /// The rule-table version (RE-5).
  final String version;

  /// By exercise id. Unmodifiable.
  final Map<String, ExerciseDefinition> exercises;

  /// The history label for [ruleId] of [exerciseId] (HE-1). An unknown
  /// exercise or rule gives [fallbackHistoryLabel], never the id itself.
  String historyLabelFor(String exerciseId, String ruleId) =>
      exercises[exerciseId]?.historyLabels[ruleId] ?? fallbackHistoryLabel;
}

/// What history shows for a flagged rep with no label in the exercise data.
const fallbackHistoryLabel = 'Form cue';
