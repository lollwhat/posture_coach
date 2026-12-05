import '../rules/content_status.dart';
import 'json_read.dart';

/// A short "learn" note for one exercise (D42, HE-2): the body parts it
/// works, the mistakes the live cues watch for, and the stop advice (D30).
/// Kept to short phrases (developer's choice, 5 Dec).
///
/// Wording rules (NF-6, D32): say what the exercise trains, never that it
/// changes posture or treats anything.
final class LearnNotes {
  LearnNotes({
    required List<String> works,
    required List<LearnMistake> mistakes,
    required this.stop,
    required this.status,
    required this.source,
  }) : works = List.unmodifiable(works),
       mistakes = List.unmodifiable(mistakes) {
    if (this.works.isEmpty) {
      throw const FormatException('Learn notes: "works" is empty');
    }
    if (this.works.any((w) => w.trim().isEmpty)) {
      throw const FormatException('Learn notes: a "works" entry is blank');
    }
    final rules = <String>{};
    for (final m in this.mistakes) {
      if (!rules.add(m.ruleId)) {
        throw FormatException('Learn notes: rule "${m.ruleId}" repeats');
      }
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory LearnNotes.fromJson(Map<String, Object?> json) {
    const type = 'Learn notes';
    return LearnNotes(
      works: readStrings(json, 'works', type),
      mistakes: [
        for (final m in readMaps(json, 'mistakes', type))
          LearnMistake.fromJson(m),
      ],
      stop: readText(json, 'stop', type),
      status: ContentStatus.fromName(readString(json, 'status', type)),
      source: readText(json, 'source', type),
    );
  }

  /// The body parts it works, each a short phrase naming the area and the
  /// muscle, e.g. "Buttocks (glutes)". Never empty. Unmodifiable.
  final List<String> works;

  /// The mistakes the cues watch for, one per enabled form rule, in data
  /// order. Unmodifiable.
  final List<LearnMistake> mistakes;

  /// The stop-and-see-a-professional advice if it causes pain (D30). Must
  /// not be removed or weakened (CLAUDE.md hard rule).
  final String stop;

  /// Review status of the wording (D19, D21).
  final ContentStatus status;

  /// Where the wording comes from. A developer note, never shown.
  final String source;
}

/// One mistake a live cue watches for, tied to the form rule that watches
/// it, so a note can never describe a check the app does not make.
final class LearnMistake {
  LearnMistake({required this.ruleId, required this.text});

  factory LearnMistake.fromJson(Map<String, Object?> json) => LearnMistake(
    ruleId: readText(json, 'rule', 'Learn mistake'),
    text: readText(json, 'text', 'Learn mistake'),
  );

  /// The id of the enabled form rule that watches for this mistake.
  final String ruleId;

  /// The mistake in a few words, e.g. "Uneven elbows".
  final String text;
}
