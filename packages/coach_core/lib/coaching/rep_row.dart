import 'coaching_session.dart';

/// One rep in a [RepRow]: its number and whether it had a form cue.
final class RepMarker {
  const RepMarker({required this.number, required this.cued});

  /// 1-based rep number within the set.
  final int number;

  /// At least one form rule flagged this rep.
  final bool cued;

  @override
  bool operator ==(Object other) =>
      other is RepMarker && other.number == number && other.cued == cued;

  @override
  int get hashCode => Object.hash(number, cued);

  @override
  String toString() => 'RepMarker($number${cued ? ', cued' : ''})';
}

/// The reps that had the form cue shown in history as [label].
final class CuedReps {
  CuedReps({required this.label, required List<int> reps})
    : reps = List.unmodifiable(reps);

  /// The history label of the rule (or rules) that flagged them (HE-1).
  final String label;

  /// Rep numbers, ascending, each once.
  final List<int> reps;

  @override
  bool operator ==(Object other) =>
      other is CuedReps &&
      other.label == label &&
      other.reps.length == reps.length &&
      Iterable<int>.generate(
        reps.length,
      ).every((i) => other.reps[i] == reps[i]);

  @override
  int get hashCode => Object.hash(label, Object.hashAll(reps));

  @override
  String toString() => 'CuedReps($label: $reps)';
}

/// The set summary's rep row (D44): one marker per rep, in order, saying
/// whether that rep had a form cue; how many reps had none; and the cued
/// reps grouped by history label. It only reads the reps and their flagged
/// rules: there is no per-rep value, and nothing here grades a rep.
///
/// Known limitation (D44): a form problem with no enabled rule (the wall
/// slide's `partial_range` is disabled) gives no flag, so such a rep shows
/// as having no form cue.
final class RepRow {
  RepRow._(List<RepMarker> markers, List<CuedReps> cued)
    : markers = List.unmodifiable(markers),
      cued = List.unmodifiable(cued);

  /// The row for [reps] (in the order done). [labelFor] gives a rule's
  /// history label; rules with the same label share one group. Groups come
  /// in the order of their first cued rep (then rule order within a rep).
  factory RepRow.of(
    List<RepResult> reps,
    String Function(String ruleId) labelFor,
  ) {
    final markers = <RepMarker>[];
    final byLabel = <String, List<int>>{};
    for (final rep in reps) {
      markers.add(RepMarker(number: rep.number, cued: rep.flagged));
      for (final ruleId in rep.flaggedRules) {
        final list = byLabel.putIfAbsent(labelFor(ruleId), () => []);
        if (list.isEmpty || list.last != rep.number) list.add(rep.number);
      }
    }
    return RepRow._(markers, [
      for (final MapEntry(key: label, value: numbers) in byLabel.entries)
        CuedReps(label: label, reps: numbers),
    ]);
  }

  /// One marker per rep, in order.
  final List<RepMarker> markers;

  /// The cued reps by history label.
  final List<CuedReps> cued;

  int get total => markers.length;

  /// Reps with no form cue.
  int get withoutCue => markers.where((m) => !m.cued).length;
}
