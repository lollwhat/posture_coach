import 'dart:convert';

import '../fixtures/recording_script.dart';
import 'form_rule.dart';
import 'json_read.dart';
import 'movement.dart';

/// One exercise's coaching data: camera view, rep or hold detection, form
/// rules and cue texts (D12). Loaded from one JSON file per exercise (RE-3).
final class ExerciseDefinition {
  ExerciseDefinition({
    required this.id,
    required this.cameraView,
    required this.movement,
    List<FormRule> rules = const [],
    Map<String, String> cues = const {},
  }) : rules = List.unmodifiable(rules),
       cues = Map.unmodifiable(cues) {
    if (!_idPattern.hasMatch(id)) {
      throw FormatException('Exercise: "id" must be snake_case', id);
    }
    final front = cameraView == CameraView.front;
    if (front && movement.driver.usesNearOrFar) {
      throw FormatException(
        'Exercise $id: a front view has no near or far side',
      );
    }
    final ids = <String>{};
    for (final r in this.rules) {
      if (!ids.add(r.id)) {
        throw FormatException('Exercise $id: rule "${r.id}" repeats');
      }
      if (!this.cues.containsKey(r.cueId)) {
        throw FormatException(
          'Exercise $id: rule "${r.id}" has no text for cue "${r.cueId}"',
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
    return ExerciseDefinition(
      id: readString(json, 'id', 'Exercise'),
      cameraView: CameraView.fromName(
        readString(json, 'cameraView', 'Exercise'),
      ),
      movement: MovementDefinition.fromJson(
        readMap(json, 'movement', 'Exercise'),
      ),
      rules: [
        if (json.containsKey('rules'))
          for (final r in readList(json, 'rules', 'Exercise'))
            switch (r) {
              final Map<String, Object?> m => FormRule.fromJson(m),
              _ => throw const FormatException('Exercise: rules must be maps'),
            },
      ],
      cues: cues,
    );
  }

  /// Stable identifier, e.g. `wall_slide`; matches the file name.
  final String id;

  /// The camera view the exercise is coached from (PP-1).
  final CameraView cameraView;

  final MovementDefinition movement;

  /// Form rules in data order, including disabled ones.
  final List<FormRule> rules;

  /// Cue texts by cue id.
  final Map<String, String> cues;

  /// Whether a session needs a near side from setup.
  bool get needsNearSide => cameraView == CameraView.side;

  static final _idPattern = RegExp(r'^[a-z][a-z0-9_]*$');
}

/// All exercise data shipped together under one rule-table version (RE-5).
///
/// The index file names the version and lists one file per exercise:
/// `{"ruleTableVersion": "0.1.0", "exercises": ["wall_slide.json", ...]}`.
/// A programme records the version it was built with.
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
    final index = _decodeMap(indexSource, 'rule table index');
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
        e = ExerciseDefinition.fromJson(_decodeMap(await readFile(file), file));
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
}

Map<String, Object?> _decodeMap(String source, String what) {
  final Object? json;
  try {
    json = jsonDecode(source);
  } on FormatException catch (e) {
    throw FormatException('$what: not valid JSON: ${e.message}');
  }
  return switch (json) {
    final Map<String, Object?> m => m,
    _ => throw FormatException('$what: top level must be a map'),
  };
}
