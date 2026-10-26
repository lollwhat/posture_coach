/// What a person was asked to do while a landmark fixture was recorded
/// (D11): for example 5 good reps, then 3 reps with trunk lean.
///
/// Fault names are **labels of what the person did on purpose**, not form
/// rules: a script never says how far is "too far" and holds no thresholds.
/// Scripts are data (JSON files); a fixture embeds a copy of the script it
/// was recorded with, so later edits to a script never change old labels.
final class RecordingScript {
  RecordingScript({
    required this.id,
    required this.exercise,
    required this.cameraView,
    required this.title,
    required this.setup,
    required List<ScriptSegment> segments,
  }) : segments = List.unmodifiable(segments) {
    _checkName(id, 'id');
    _checkName(exercise, 'exercise');
    if (this.segments.isEmpty) {
      throw const FormatException('RecordingScript: "segments" is empty');
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory RecordingScript.fromJson(Map<String, Object?> json) {
    final rawSegments = switch (json['segments']) {
      final List<Object?> l => l,
      _ => throw FormatException(
        'RecordingScript: "segments" must be a list',
        json,
      ),
    };
    return RecordingScript(
      id: _readString(json, 'id', 'RecordingScript'),
      exercise: _readString(json, 'exercise', 'RecordingScript'),
      cameraView: CameraView.fromName(
        _readString(json, 'cameraView', 'RecordingScript'),
      ),
      title: _readString(json, 'title', 'RecordingScript'),
      setup: _readString(json, 'setup', 'RecordingScript'),
      segments: [
        for (final s in rawSegments)
          switch (s) {
            final Map<String, Object?> m => ScriptSegment.fromJson(m),
            _ => throw FormatException(
              'RecordingScript: each segment must be a map',
              json,
            ),
          },
      ],
    );
  }

  /// Stable identifier, e.g. `wall_slide_front_v1`. Bump the suffix rather
  /// than changing what an existing id means.
  final String id;

  /// Exercise identifier, e.g. `wall_slide`.
  final String exercise;

  /// The camera view the script is written for.
  final CameraView cameraView;

  /// Short human-readable name for the picker.
  final String title;

  /// Placement and starting position, read to the person before recording.
  final String setup;

  /// The blocks of reps, in the order they are performed.
  final List<ScriptSegment> segments;

  /// Total reps the person was asked to do.
  int get expectedRepCount => segments.fold(0, (sum, s) => sum + s.reps);

  /// The deliberate fault for each rep, in order (index 0 is rep 1). `null`
  /// means a rep done as well as the person could.
  List<String?> get repFaults => [
    for (final s in segments) ...List.filled(s.reps, s.fault),
  ];

  Map<String, Object?> toJson() => {
    'id': id,
    'exercise': exercise,
    'cameraView': cameraView.name,
    'title': title,
    'setup': setup,
    'segments': [for (final s in segments) s.toJson()],
  };
}

/// A block of consecutive reps done the same way.
final class ScriptSegment {
  ScriptSegment({required this.reps, this.fault, required this.instruction}) {
    if (reps < 1) {
      throw FormatException('ScriptSegment: "reps" must be >= 1, was $reps');
    }
    if (fault case final f?) _checkName(f, 'fault');
  }

  /// Throws [FormatException] if [json] is malformed.
  factory ScriptSegment.fromJson(Map<String, Object?> json) => ScriptSegment(
    reps: switch (json['reps']) {
      final int v => v,
      _ => throw FormatException('ScriptSegment: "reps" must be an int', json),
    },
    fault: switch (json['fault']) {
      null => null,
      final String v => v,
      _ => throw FormatException(
        'ScriptSegment: "fault" must be a string or null',
        json,
      ),
    },
    instruction: _readString(json, 'instruction', 'ScriptSegment'),
  );

  final int reps;

  /// Label of the deliberate fault, e.g. `trunkLean`, or `null` for reps
  /// done as well as the person could.
  final String? fault;

  /// What the person is told to do, e.g. "Let your trunk tip forward".
  final String instruction;

  Map<String, Object?> toJson() => {
    'reps': reps,
    'fault': fault,
    'instruction': instruction,
  };
}

/// The camera's view of the body.
enum CameraView {
  /// The person faces the camera.
  front,

  /// The person is side-on to the camera.
  side;

  /// Throws [FormatException] for an unknown name.
  static CameraView fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown camera view "$name"'));
}

/// Identifiers are lowerCamel or snake_case ASCII, so they are safe in file
/// names and as JSON keys.
final _namePattern = RegExp(r'^[a-z][a-zA-Z0-9_]*$');

void _checkName(String value, String field) {
  if (!_namePattern.hasMatch(value)) {
    throw FormatException('"$field" must match ${_namePattern.pattern}', value);
  }
}

String _readString(Map<String, Object?> json, String key, String type) =>
    switch (json[key]) {
      final String v => v,
      _ => throw FormatException('$type: "$key" must be a string', json),
    };
