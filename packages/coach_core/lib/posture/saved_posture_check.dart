import '../coaching/json_read.dart';
import '../coaching/measurement.dart';
import 'posture_capture.dart';

/// The measures a posture check stores (D31). See `posture_measures.dart`.
enum PostureMeasure {
  /// Degrees: near shoulder to near ear line above the horizontal.
  headAngle,

  /// Torso lengths the near shoulder sits ahead of the near hip.
  shoulderAheadOfHip;

  static PostureMeasure fromName(String name) => values.firstWhere(
    (m) => m.name == name,
    orElse: () => throw FormatException('Unknown posture measure "$name"'),
  );
}

/// A finished posture check as stored (HE-5, spec 8.2 "Snapshot"): when,
/// which side faced the camera, how many captures were averaged and the
/// averaged value of each measure. Never images or landmarks (NF-4).
final class SavedPostureCheck {
  SavedPostureCheck({
    required this.checkedAt,
    required this.nearSide,
    required this.captures,
    required Map<PostureMeasure, double> values,
  }) : values = Map.unmodifiable(values) {
    if (captures < 1) {
      throw ArgumentError.value(captures, 'captures', 'must be at least 1');
    }
    if (values.isEmpty) {
      throw ArgumentError.value(values, 'values', 'must not be empty');
    }
    for (final v in values.values) {
      if (!v.isFinite) throw ArgumentError.value(v, 'values', 'not finite');
    }
  }

  /// [check] as stored, or `null` unless every capture gave both measures
  /// (a check averaged over fewer captures is not mixed in, D31).
  static SavedPostureCheck? fromCheck(
    PostureCheck check, {
    required DateTime checkedAt,
    required Side nearSide,
  }) {
    final head = check.headAngle;
    final shoulder = check.shoulderAheadOfHip;
    if (head == null || shoulder == null) return null;
    return SavedPostureCheck(
      checkedAt: checkedAt,
      nearSide: nearSide,
      captures: check.captures.length,
      values: {
        PostureMeasure.headAngle: head,
        PostureMeasure.shoulderAheadOfHip: shoulder,
      },
    );
  }

  final DateTime checkedAt;
  final Side nearSide;
  final int captures;
  final Map<PostureMeasure, double> values;

  double? operator [](PostureMeasure m) => values[m];

  Map<String, Object?> toJson() => {
    'checkedAtUs': checkedAt.microsecondsSinceEpoch,
    'nearSide': nearSide.name,
    'captures': captures,
    'values': {for (final e in values.entries) e.key.name: e.value},
  };

  /// Throws [FormatException] if [json] is malformed.
  factory SavedPostureCheck.fromJson(Map<String, Object?> json) {
    const type = 'SavedPostureCheck';
    final values = readMap(json, 'values', type);
    try {
      return SavedPostureCheck(
        checkedAt: DateTime.fromMicrosecondsSinceEpoch(
          readInt(json, 'checkedAtUs', type),
        ),
        nearSide: Side.fromName(readString(json, 'nearSide', type)),
        captures: readInt(json, 'captures', type),
        values: {
          for (final key in values.keys)
            PostureMeasure.fromName(key): readDouble(values, key, type),
        },
      );
    } on ArgumentError catch (e) {
      throw FormatException('$type: ${e.message}', json);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is SavedPostureCheck &&
      other.checkedAt == checkedAt &&
      other.nearSide == nearSide &&
      other.captures == captures &&
      other.values.length == values.length &&
      values.entries.every((e) => other.values[e.key] == e.value);

  @override
  int get hashCode => Object.hash(
    checkedAt,
    nearSide,
    captures,
    Object.hashAllUnordered(values.entries.map((e) => (e.key, e.value))),
  );

  @override
  String toString() => 'SavedPostureCheck(${toJson()})';
}

/// The checks [current] may be compared with: the user's own checks on the
/// same side (sides are never pooled: each side's landmarks are a different
/// measurement), taken before it, newest first. Never a population norm
/// (D31).
List<SavedPostureCheck> earlierChecks(
  Iterable<SavedPostureCheck> all,
  SavedPostureCheck current,
) => [
  for (final c in all)
    if (c.nearSide == current.nearSide &&
        c.checkedAt.isBefore(current.checkedAt))
      c,
]..sort((a, b) => b.checkedAt.compareTo(a.checkedAt));
