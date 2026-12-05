import '../rules/content_status.dart';
import 'json_read.dart';

/// A short "learn" note for one exercise (D42, HE-2): what it works, what the
/// user may feel, and the mistakes the live cues watch for.
///
/// Wording rules (NF-6, D32): say what the exercise trains, never that it
/// changes posture or treats anything.
final class LearnNotes {
  LearnNotes({
    required this.works,
    required this.feel,
    required List<LearnMistake> mistakes,
    required this.status,
    required this.source,
  }) : mistakes = List.unmodifiable(mistakes) {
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
      works: readText(json, 'works', type),
      feel: readText(json, 'feel', type),
      mistakes: [
        for (final m in readMaps(json, 'mistakes', type))
          LearnMistake.fromJson(m),
      ],
      status: ContentStatus.fromName(readString(json, 'status', type)),
      source: readText(json, 'source', type),
    );
  }

  /// What the exercise works, in plain words.
  final String works;

  /// What the user may feel while doing it, with the stop advice (D30).
  final String feel;

  /// The mistakes the cues watch for, one per enabled form rule, in data
  /// order. Unmodifiable.
  final List<LearnMistake> mistakes;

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

  /// The note shown to the user.
  final String text;
}
