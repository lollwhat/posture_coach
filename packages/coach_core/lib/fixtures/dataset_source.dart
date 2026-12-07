/// Where a fixture converted from a public dataset came from, and which
/// evaluation set it belongs to (D50, sprint module D3).
///
/// Optional in the fixture header: the developer's own recordings have none.
/// Dataset fixtures and the landmarks in them stay outside the repository
/// (D50(f)); only hand-made test fixtures using this block are committed.
final class DatasetSource {
  DatasetSource({
    required this.name,
    required this.citation,
    required this.licence,
    required this.recordingId,
    required this.sourceCamera,
    required this.set,
    required this.landmarkSource,
    required this.likelihoodMapping,
    this.exerciseSubtype,
    Map<String, String> jointMapping = const {},
    List<ExcludedRep> excludedReps = const [],
  }) : jointMapping = Map.unmodifiable(jointMapping),
       excludedReps = List.unmodifiable(excludedReps) {
    for (final (key, value) in [
      ('name', name),
      ('citation', citation),
      ('licence', licence),
      ('recordingId', recordingId),
      ('sourceCamera', sourceCamera),
      ('landmarkSource', landmarkSource),
      ('likelihoodMapping', likelihoodMapping),
    ]) {
      if (value.trim().isEmpty) {
        throw FormatException('DatasetSource: "$key" must not be empty');
      }
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory DatasetSource.fromJson(Map<String, Object?> json) {
    String readString(String key) => switch (json[key]) {
      final String v => v,
      _ => throw FormatException('DatasetSource: "$key" must be a string'),
    };
    return DatasetSource(
      name: readString('name'),
      citation: readString('citation'),
      licence: readString('licence'),
      recordingId: readString('recordingId'),
      sourceCamera: readString('sourceCamera'),
      set: EvaluationSet.fromName(readString('set')),
      landmarkSource: readString('landmarkSource'),
      likelihoodMapping: readString('likelihoodMapping'),
      exerciseSubtype: switch (json['exerciseSubtype']) {
        null => null,
        final String v => v,
        _ => throw const FormatException(
          'DatasetSource: "exerciseSubtype" must be a string or null',
        ),
      },
      jointMapping: switch (json['jointMapping']) {
        null => const {},
        final Map<String, Object?> m => {
          for (final MapEntry(:key, :value) in m.entries)
            key: switch (value) {
              final String v => v,
              _ => throw const FormatException(
                'DatasetSource: "jointMapping" values must be strings',
              ),
            },
        },
        _ => throw const FormatException(
          'DatasetSource: "jointMapping" must be a map',
        ),
      },
      excludedReps: switch (json['excludedReps']) {
        null => const [],
        final List<Object?> l => [
          for (final e in l)
            switch (e) {
              final Map<String, Object?> m => ExcludedRep.fromJson(m),
              _ => throw const FormatException(
                'DatasetSource: each excluded rep must be a map',
              ),
            },
        ],
        _ => throw const FormatException(
          'DatasetSource: "excludedReps" must be a list',
        ),
      },
    );
  }

  /// Short dataset name, e.g. `REHAB24-6`.
  final String name;

  /// Full citation of the dataset (credit required by its licence).
  final String citation;

  /// Licence of the source data, e.g. `CC BY-NC 4.0`.
  final String licence;

  /// The dataset's own id of the recording, e.g. `PM_008`.
  final String recordingId;

  /// The dataset camera the landmarks come from, e.g. `Camera18`.
  final String sourceCamera;

  /// Tuning or held-out, from the pre-registration's subject split.
  final EvaluationSet set;

  /// How the landmarks were made, e.g. the pose model and its version, or
  /// "mocap 2D joints" for the motion-capture reference.
  final String landmarkSource;

  /// How the source's confidence became [Landmark.likelihood], in words.
  final String likelihoodMapping;

  /// Side or leg used, as the dataset names it (e.g. `front leg left`), or
  /// `null` if the exercise has none.
  final String? exerciseSubtype;

  /// App joint name to source joint name, for sources whose skeleton differs
  /// from the app's (e.g. motion-capture joints). Empty when the source has
  /// the app's 33 landmarks.
  final Map<String, String> jointMapping;

  /// Reps in the recording that are not labelled, each with the reason
  /// (pre-registration exclusions).
  final List<ExcludedRep> excludedReps;

  Map<String, Object?> toJson() => {
    'name': name,
    'citation': citation,
    'licence': licence,
    'recordingId': recordingId,
    'sourceCamera': sourceCamera,
    'set': set.jsonName,
    'landmarkSource': landmarkSource,
    'likelihoodMapping': likelihoodMapping,
    'exerciseSubtype': exerciseSubtype,
    'jointMapping': jointMapping,
    'excludedReps': [for (final e in excludedReps) e.toJson()],
  };
}

/// The evaluation half a dataset recording belongs to (D26, D50).
enum EvaluationSet {
  tuning('tuning'),
  heldOut('held-out');

  const EvaluationSet(this.jsonName);

  /// The name written in fixture files.
  final String jsonName;

  /// Throws [FormatException] for an unknown name.
  static EvaluationSet fromName(String name) => values.firstWhere(
    (s) => s.jsonName == name,
    orElse: () => throw FormatException('Unknown evaluation set "$name"'),
  );
}

/// A rep of the source recording left out of the labels, and why.
final class ExcludedRep {
  ExcludedRep({required this.repetition, required this.reason}) {
    if (repetition < 1) {
      throw FormatException(
        'ExcludedRep: "repetition" must be >= 1, was $repetition',
      );
    }
    if (reason.trim().isEmpty) {
      throw const FormatException('ExcludedRep: "reason" must not be empty');
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory ExcludedRep.fromJson(Map<String, Object?> json) => ExcludedRep(
    repetition: switch (json['repetition']) {
      final int v => v,
      _ => throw const FormatException(
        'ExcludedRep: "repetition" must be an int',
      ),
    },
    reason: switch (json['reason']) {
      final String v => v,
      _ => throw const FormatException(
        'ExcludedRep: "reason" must be a string',
      ),
    },
  );

  /// The dataset's repetition number (1-based).
  final int repetition;
  final String reason;

  Map<String, Object?> toJson() => {'repetition': repetition, 'reason': reason};
}

/// One rep labelled by the source dataset: where it is on the frame clock
/// and whether it was done correctly.
final class LabelledRep {
  LabelledRep({
    required this.repetition,
    required this.start,
    required this.end,
    required this.correct,
  }) {
    if (repetition < 1) {
      throw FormatException(
        'LabelledRep: "repetition" must be >= 1, was $repetition',
      );
    }
    if (start < Duration.zero || end < start) {
      throw FormatException(
        'LabelledRep: rep $repetition must have 0 <= start <= end, was '
        '$start to $end',
      );
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory LabelledRep.fromJson(Map<String, Object?> json) {
    int readInt(String key) => switch (json[key]) {
      final int v => v,
      _ => throw FormatException('LabelledRep: "$key" must be an int'),
    };
    return LabelledRep(
      repetition: readInt('repetition'),
      start: Duration(microseconds: readInt('startUs')),
      end: Duration(microseconds: readInt('endUs')),
      correct: switch (json['correct']) {
        final bool v => v,
        _ => throw const FormatException(
          'LabelledRep: "correct" must be a bool',
        ),
      },
    );
  }

  /// The dataset's repetition number (1-based).
  final int repetition;

  /// Capture time of the rep's first frame.
  final Duration start;

  /// Capture time of the rep's last frame.
  final Duration end;

  /// The dataset's label: done correctly or not.
  final bool correct;

  Map<String, Object?> toJson() => {
    'repetition': repetition,
    'startUs': start.inMicroseconds,
    'endUs': end.inMicroseconds,
    'correct': correct,
  };
}
