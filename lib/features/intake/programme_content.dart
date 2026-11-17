import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reads one text asset by its full path.
typedef AssetReader = Future<String> Function(String path);

const _programmeDir = 'assets/programme';
const _exerciseDir = 'assets/exercises';

/// Loads the questionnaire, the programme rule table and the ids of the
/// exercises that have coaching data, and builds the rule engine from them.
///
/// The engine only offers exercises that have a coaching file (D16).
/// Throws if any file is missing or malformed, or if the files do not fit
/// together. Callers treat that as a hard stop (D19).
Future<ProgrammeRuleEngine> loadProgrammeEngine(AssetReader read) async {
  final questionnaire = IntakeQuestionnaire.parse(
    await read('$_programmeDir/intake_questions.json'),
  );
  final table = ProgrammeRuleTable.parse(
    await read('$_programmeDir/programme_rules.json'),
  );
  final coaching = await ExerciseTable.load(
    await read('$_exerciseDir/rule_table.json'),
    (file) => read('$_exerciseDir/$file'),
  );
  return ProgrammeRuleEngine(
    questionnaire: questionnaire,
    table: table,
    coachableExerciseIds: coaching.exercises.keys.toSet(),
  );
}

/// Whether intake may run on the loaded content (D19).
sealed class ContentGate {
  const ContentGate();

  /// Decides for a loaded [engine]. Placeholder content only passes when
  /// [allowPlaceholder] is true, and then intake shows a banner.
  factory ContentGate.forEngine(
    ProgrammeRuleEngine engine, {
    required bool allowPlaceholder,
  }) {
    if (!engine.usesPlaceholderContent) return ContentReady(engine);
    return allowPlaceholder
        ? ContentReady(engine, showPlaceholderBanner: true)
        : const ContentNotReady();
  }
}

/// Intake may run.
final class ContentReady extends ContentGate {
  const ContentReady(this.engine, {this.showPlaceholderBanner = false});

  final ProgrammeRuleEngine engine;

  /// The content is a placeholder, allowed only in a debug build.
  final bool showPlaceholderBanner;
}

/// The content is still a placeholder and this build must not show it.
final class ContentNotReady extends ContentGate {
  const ContentNotReady();
}

/// The content could not be loaded. A hard stop: there is no default
/// programme.
final class ContentLoadFailed extends ContentGate {
  const ContentLoadFailed(this.detail);

  /// For the developer; shown only in debug builds.
  final String detail;
}

final assetReaderProvider = Provider<AssetReader>(
  (ref) => rootBundle.loadString,
);

/// True only in a debug build. Release and profile builds refuse placeholder
/// content (D19).
final allowPlaceholderContentProvider = Provider<bool>((ref) => kDebugMode);

/// Loads the content once and decides whether intake may run. Never
/// completes with an error: a failure is a [ContentLoadFailed].
final contentGateProvider = FutureProvider<ContentGate>((ref) async {
  final ProgrammeRuleEngine engine;
  try {
    engine = await loadProgrammeEngine(ref.watch(assetReaderProvider));
  } catch (e) {
    // Missing assets surface as Errors, malformed ones as FormatException;
    // every kind of failure stops the flow.
    return ContentLoadFailed('$e');
  }
  return ContentGate.forEngine(
    engine,
    allowPlaceholder: ref.watch(allowPlaceholderContentProvider),
  );
});
