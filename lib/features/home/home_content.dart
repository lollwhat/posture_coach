import 'package:coach_core/coach_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/content_assets.dart';

const homePath = 'assets/programme/home.json';
const programmeRulesPath = 'assets/programme/programme_rules.json';
const _exerciseDir = 'assets/exercises';

/// Loads what the home and exercise screens show (D40, D43(b)): the home
/// catalogue, the programme catalogue (name, dosage, `perSide`) and the
/// exercise files (coaching data, learn notes). The intake questionnaire is
/// not needed and not read.
///
/// Throws if any file is missing or malformed, or if the files do not fit
/// together. Callers treat that as a hard stop (D19).
Future<HomeContent> loadHomeContent(AssetReader read) async => HomeContent(
  home: HomeCatalogue.parse(await read(homePath)),
  catalogue: ProgrammeRuleTable.parse(await read(programmeRulesPath)),
  exercises: await ExerciseTable.load(
    await read('$_exerciseDir/rule_table.json'),
    (file) => read('$_exerciseDir/$file'),
  ),
);

/// Whether the home flow may run on the loaded content (D19).
sealed class HomeContentGate {
  const HomeContentGate();

  /// Decides for loaded [content]. Placeholder content only passes when
  /// [allowPlaceholder] is true, and then the app shows a banner.
  factory HomeContentGate.forContent(
    HomeContent content, {
    required bool allowPlaceholder,
  }) {
    if (!content.isPlaceholder) return HomeContentReady(content);
    return allowPlaceholder
        ? HomeContentReady(content, showPlaceholderBanner: true)
        : const HomeContentNotReady();
  }
}

/// The home flow may run.
final class HomeContentReady extends HomeContentGate {
  const HomeContentReady(this.content, {this.showPlaceholderBanner = false});

  final HomeContent content;

  /// The content is a placeholder, allowed only in a debug build.
  final bool showPlaceholderBanner;
}

/// The content is still a placeholder and this build must not show it.
final class HomeContentNotReady extends HomeContentGate {
  const HomeContentNotReady();
}

/// The content could not be loaded. A hard stop: there is no default
/// content.
final class HomeContentLoadFailed extends HomeContentGate {
  const HomeContentLoadFailed(this.detail);

  /// For the developer; shown only in debug builds.
  final String detail;
}

/// Loads the home content once and decides whether the home flow may run.
/// Never completes with an error: a failure is a [HomeContentLoadFailed].
///
/// Not used by any screen until M8, which replaces the intake gate
/// (`contentGateProvider`) with this one.
final homeContentGateProvider = FutureProvider<HomeContentGate>((ref) async {
  final HomeContent content;
  try {
    content = await loadHomeContent(ref.watch(assetReaderProvider));
  } catch (e) {
    // Missing assets surface as Errors, malformed ones as FormatException;
    // every kind of failure stops the flow.
    return HomeContentLoadFailed('$e');
  }
  return HomeContentGate.forContent(
    content,
    allowPlaceholder: ref.watch(allowPlaceholderContentProvider),
  );
});
