import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/accessible_layout.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/list_row.dart';
import '../../app/widgets/states.dart';
import '../exercise/dose_text.dart';
import '../exercise/exercise_figure.dart';
import '../history/history_providers.dart';
import '../home/content_screens.dart';
import '../home/exercise_text.dart';
import '../home/home_content.dart';
import '../home/last_time_provider.dart';
import 'library.dart';

/// The Exercises tab (D51, HO-1, `Exercises.html`): every library exercise
/// with its figure, name, default dose, camera view and "Last time" line,
/// filtered by body part. Tapping one opens its exercise screen.
///
/// In [pickMode] (the routine builder's Add exercise, R4) a tap closes the
/// screen and gives back the exercise id instead
/// (`context.push<String>(Routes.pickExercise)`).
///
/// The content gate (D19) decides first, as on Home.
class ExercisesScreen extends ConsumerWidget {
  const ExercisesScreen({super.key, this.pickMode = false});

  final bool pickMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(homeContentGateProvider)) {
      AsyncData(
        value: HomeContentReady(:final content, :final showPlaceholderBanner),
      ) =>
        _Exercises(
          content: content,
          showPlaceholderBanner: showPlaceholderBanner,
          pickMode: pickMode,
        ),
      AsyncData(value: HomeContentNotReady()) =>
        const ContentStopScreen.notReady(),
      AsyncData(value: HomeContentLoadFailed(:final detail)) =>
        ContentStopScreen.loadFailed(detail: detail),
      AsyncError(:final error) => ContentStopScreen.loadFailed(
        detail: '$error',
      ),
      _ => const Scaffold(body: LoadingState()),
    };
  }
}

class _Exercises extends StatefulWidget {
  const _Exercises({
    required this.content,
    required this.showPlaceholderBanner,
    required this.pickMode,
  });

  final HomeContent content;
  final bool showPlaceholderBanner;
  final bool pickMode;

  @override
  State<_Exercises> createState() => _ExercisesState();
}

class _ExercisesState extends State<_Exercises> {
  /// The selected body part's id; null is All.
  String? _part;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final all = libraryExercises(widget.content);
    final shown = [
      for (final e in all)
        if (_part == null || e.bodyParts.any((p) => p.id == _part)) e,
    ];
    return Scaffold(
      appBar: widget.pickMode
          ? AppBar(
              leading: IconButton(
                key: const ValueKey('pick_close'),
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: () => context.pop(),
              ),
            )
          : null,
      body: SafeArea(
        child: ListView(
          key: const ValueKey('exercises_list'),
          padding: const EdgeInsets.fromLTRB(
            Spacing.screen,
            Spacing.l,
            Spacing.screen,
            Spacing.xl,
          ),
          children: [
            if (widget.showPlaceholderBanner) ...[
              const PlaceholderContentBanner(),
              const SizedBox(height: Spacing.l),
            ],
            ScreenHeading(
              widget.pickMode ? 'Add an exercise' : 'Exercises',
              style: text.headlineMedium,
            ),
            const SizedBox(height: Spacing.xs),
            Text(
              "Coached with your phone's camera",
              style: text.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Spacing.l),
            Wrap(
              spacing: Spacing.s,
              runSpacing: Spacing.s,
              children: [
                FilterPill(
                  key: const ValueKey('filter_all'),
                  label: 'All',
                  selected: _part == null,
                  onTap: () => setState(() => _part = null),
                ),
                for (final part in widget.content.home.bodyParts)
                  FilterPill(
                    key: ValueKey('filter_${part.id}'),
                    label: part.label,
                    selected: _part == part.id,
                    onTap: () => setState(() => _part = part.id),
                  ),
              ],
            ),
            const SizedBox(height: Spacing.l),
            for (final e in shown) ...[
              _ExerciseRow(
                entry: e,
                timing: widget.content.catalogue.timing,
                onTap: () {
                  final id = e.catalogue.id;
                  if (widget.pickMode) {
                    context.pop(id);
                  } else {
                    context.push<void>(Routes.exercise(id));
                  }
                },
                pickMode: widget.pickMode,
              ),
              const SizedBox(height: Spacing.m),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExerciseRow extends ConsumerWidget {
  const _ExerciseRow({
    required this.entry,
    required this.timing,
    required this.onTap,
    required this.pickMode,
  });

  final LibraryExercise entry;
  final TimingEstimates timing;
  final VoidCallback onTap;
  final bool pickMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = entry.catalogue.id;
    // No line until the history is read, or if it cannot be, or when the
    // database could not be opened: "Not done yet" would be a claim about
    // data that is not there (as on Home).
    final notSaved = ref.watch(storedAtStartProvider.select((s) => s.notSaved));
    final last = notSaved ? null : ref.watch(lastTimeProvider(id)).asData;
    final dose = Dose.defaultFor(entry.catalogue, timing);
    final perSide = entry.catalogue.dosage.perSide;
    final view = cameraViewText(entry.exercise.cameraView);
    // Screen readers read "·" aloud, so the spoken forms use commas (D62).
    return FigureListRow(
      key: ValueKey('exercise_$id'),
      title: entry.catalogue.name,
      subtitle: '${doseText(dose, perSide: perSide)} · $view',
      subtitleSpoken: '${doseSpokenText(dose, perSide: perSide)}, $view',
      detail: last == null ? null : lastTimeText(last.value),
      detailSpoken: last == null
          ? null
          : lastTimeText(last.value, spoken: true),
      featured: true,
      figure: ExerciseFigure(exercise: entry.exercise, size: 92),
      semanticsHint: pickMode ? 'Adds it' : 'Opens the exercise',
      onTap: onTap,
    );
  }
}

/// A body-part filter chip (D54): grey, or blue with a tick and a heavier
/// label when selected, so selection is not colour alone (principle 2).
/// Announced as a selected button.
class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? colors.onAccent : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Ink(
            decoration: ShapeDecoration(
              color: selected ? colors.accent : colors.row,
              shape: const StadiumBorder(),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: Sizes.minTapTarget,
                minWidth: Sizes.minTapTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.s,
                  vertical: Spacing.s,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected) ...[
                      Icon(Icons.check, size: Sizes.icon, color: fg),
                      const SizedBox(width: Spacing.xs),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: fg)
                            .withWeight(
                              selected ? FontWeight.w600 : FontWeight.w400,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
