import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/accessible_layout.dart';
import '../../app/dev_tools.dart';
import '../../app/routes.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/cards.dart';
import '../../app/widgets/states.dart';
import '../exercise/set_offer.dart';
import '../history/history_providers.dart';
import 'content_screens.dart';
import 'exercise_text.dart';
import 'home_content.dart';
import 'last_time_provider.dart';

/// Home (D40, D43(b)): one card per body part from the home catalogue, in
/// its order. Tapping a card expands it to that body part's exercise cards
/// (name, dosage, camera view, last time); tapping it again collapses it. An exercise
/// card opens the exercise screen.
///
/// The content gate (D19) decides first: placeholder content in a release
/// build, or content that cannot be loaded, stops here.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(homeContentGateProvider)) {
      AsyncData(
        value: HomeContentReady(:final content, :final showPlaceholderBanner),
      ) =>
        _Home(content: content, showPlaceholderBanner: showPlaceholderBanner),
      AsyncData(value: HomeContentNotReady()) =>
        const ContentStopScreen.notReady(),
      AsyncData(value: HomeContentLoadFailed(:final detail)) =>
        ContentStopScreen.loadFailed(detail: detail),
      // The gate never completes with an error; treat one as a load failure.
      AsyncError(:final error) => ContentStopScreen.loadFailed(
        detail: '$error',
      ),
      _ => const Scaffold(body: LoadingState()),
    };
  }
}

class _Home extends ConsumerWidget {
  const _Home({required this.content, required this.showPlaceholderBanner});

  final HomeContent content;
  final bool showPlaceholderBanner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notSaved = ref.watch(storedAtStartProvider.select((s) => s.notSaved));
    final scrollBanner = actionsScrollWithContent(context);
    return Scaffold(
      appBar: AppBar(
        title: const AppBarTitle('Formly'),
        actions: [
          const DevToolsButton(),
          IconButton(
            key: const ValueKey('open_history'),
            tooltip: 'History',
            icon: const Icon(Icons.history),
            onPressed: () => context.push<void>(Routes.history),
          ),
          IconButton(
            key: const ValueKey('open_about'),
            tooltip: 'About',
            icon: const Icon(Icons.info_outline),
            onPressed: () => context.push<void>(Routes.about),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Pinned, unless large text needs the room (NF-8).
            if (showPlaceholderBanner && !scrollBanner)
              const PlaceholderContentBanner(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(Spacing.screen),
                children: [
                  if (showPlaceholderBanner && scrollBanner) ...[
                    const PlaceholderContentBanner(),
                    const SizedBox(height: Spacing.l),
                  ],
                  ScreenHeading(
                    'Choose an exercise',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (notSaved) ...[
                    const SizedBox(height: Spacing.s),
                    const Text(
                      // The database could not be opened (main.dart).
                      "Your exercises can't be saved on this phone right now, "
                      'so nothing you do will be kept after the app closes.',
                      key: ValueKey('not_saved'),
                    ),
                  ],
                  const SizedBox(height: Spacing.l),
                  for (final part in content.home.bodyParts) ...[
                    BodyPartCard(
                      key: PageStorageKey('body_part_${part.id}'),
                      title: part.label,
                      subtitle: exerciseCountText(part.exerciseIds.length),
                      icon: _icon(part.id),
                      children: [
                        for (final id in part.exerciseIds)
                          _ExerciseCardFor(content: content, exerciseId: id),
                      ],
                    ),
                    const SizedBox(height: Spacing.m),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Decorative only; the label names the body part.
  static IconData _icon(String bodyPartId) => switch (bodyPartId) {
    'shoulders_upper_back' => Icons.accessibility_new,
    'hips_legs' => Icons.directions_walk,
    _ => Icons.fitness_center,
  };
}

/// An exercise card with the exercise's current set level in its dosage.
class _ExerciseCardFor extends ConsumerWidget {
  const _ExerciseCardFor({required this.content, required this.exerciseId});

  final HomeContent content;
  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // HomeContent guarantees both for every exercise on a home card.
    final catalogue = content.catalogue.exercises[exerciseId]!;
    final exercise = content.exercises.exercises[exerciseId]!;
    // Until the stored level is read (or if it cannot be), the starting
    // sets.
    final sets =
        ref.watch(exerciseSetLevelProvider(exerciseId)).value?.sets ??
        SetProgression.startingSets;
    // No line until the history is read, or if it cannot be, or when the
    // database could not be opened (the history on the phone is then not
    // what is being read): "Not done yet" would be a claim about data that
    // is not there.
    final notSaved = ref.watch(storedAtStartProvider.select((s) => s.notSaved));
    final last = notSaved
        ? null
        : ref.watch(lastTimeProvider(exerciseId)).asData;
    return ExerciseCard(
      key: ValueKey('exercise_$exerciseId'),
      name: catalogue.name,
      dosage: dosageText(catalogue.dosage, sets: sets),
      cameraView: cameraViewText(exercise.cameraView),
      lastTime: last == null ? null : lastTimeText(last.value),
      lastTimeSpoken: last == null
          ? null
          : lastTimeText(last.value, spoken: true),
      onTap: () => context.push<void>(Routes.exercise(exerciseId)),
    );
  }
}
