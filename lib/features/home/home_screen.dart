import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/accessible_layout.dart';
import '../../app/dev_tools.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/list_row.dart';
import '../../app/widgets/states.dart';
import '../exercise/exercise_figure.dart';
import '../history/history_providers.dart';
import '../history/routine_run_repository.dart';
import '../routines/routine_start.dart';
import 'content_screens.dart';
import 'home_content.dart';
import 'home_text.dart';
import 'presets_provider.dart';

/// The Home tab (R4, D51, `Main.html`): today and the week's finished runs,
/// the routine run last (or the first preset) with Start, the presets, and
/// the user's own routines with "+ New".
///
/// The week strip is a count only: no streak, and nothing is lost when a
/// week is missed (NF-6). A routine opens in the builder, where it can be
/// started, changed or deleted; a preset starts, and its pencil opens it in
/// the builder (D62).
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

/// What the routine card shows: a routine to start, as a stored routine or
/// a preset, and when it was last run (null for a preset never run).
typedef _CardRoutine = ({
  Routine routine,
  String? presetId,
  DateTime? lastDone,
});

class _Home extends ConsumerStatefulWidget {
  const _Home({required this.content, required this.showPlaceholderBanner});

  final HomeContent content;
  final bool showPlaceholderBanner;

  @override
  ConsumerState<_Home> createState() => _HomeState();
}

/// Rebuilds at the next local midnight and when the app comes back to the
/// front, so the weekday, date line and week strip roll over while the app
/// stays open (R4's known issue, fixed for D62).
class _HomeState extends ConsumerState<_Home> with WidgetsBindingObserver {
  Timer? _midnight;

  HomeContent get content => widget.content;
  bool get showPlaceholderBanner => widget.showPlaceholderBanner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _armMidnight();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _rollOver();
  }

  /// A timer that rolls Home over just after the current local day ends.
  void _armMidnight() {
    _midnight?.cancel();
    final now = ref.read(clockProvider)().toLocal();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(
      next.difference(now) + const Duration(seconds: 1),
      _rollOver,
    );
  }

  void _rollOver() {
    if (!mounted) return;
    setState(() {});
    _armMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notSaved = ref.watch(storedAtStartProvider.select((s) => s.notSaved));
    final now = ref.watch(clockProvider)();
    final presets = ref.watch(availablePresetsProvider);
    final routines = ref.watch(savedRoutinesProvider);
    final runs = ref.watch(storedRunsProvider);
    final text = Theme.of(context).textTheme;
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;

    // Read errors leave the lists empty: Home still offers the presets and
    // New. While loading, the card waits rather than show the wrong routine.
    // A refresh after a save keeps the old value: only the first load waits.
    final loaded = routines.hasValue && runs.hasValue;
    final saved = routines.value ?? const <Routine>[];
    // Only runs with a saved set count, as in History (R5, #83): a run
    // stopped before its first rep saved nothing (developer's decision,
    // 10 Dec), so it is not a session or the card's "Last done".
    final stored = [
      for (final r in runs.value ?? const <StoredRun>[])
        if (shownInHistory(r)) r,
    ];
    final week = WeekActivity.of(now, [
      for (final r in stored)
        if (r.status == RunStatus.finished) ?r.finishedAt,
    ]);
    final card = loaded ? _cardRoutine(saved, presets, stored) : null;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          key: const ValueKey('home_list'),
          // Tight to the mockup: with two saved routines everything fits
          // above the tab bar on a 390 × 844 phone (R4).
          padding: const EdgeInsets.fromLTRB(
            Spacing.screen,
            Spacing.s,
            Spacing.screen,
            Spacing.xl,
          ),
          children: [
            if (showPlaceholderBanner) ...[
              const PlaceholderContentBanner(),
              const SizedBox(height: Spacing.l),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ScreenHeading(
                        weekdayText(now),
                        style: text.headlineMedium,
                      ),
                      const SizedBox(height: Spacing.xs),
                      // Its own item, read after the day's heading.
                      Semantics(
                        container: true,
                        child: Text(
                          homeDateLineText(now, week.sessions),
                          key: const ValueKey('home_date_line'),
                          style: text.bodyMedium?.copyWith(color: secondary),
                        ),
                      ),
                    ],
                  ),
                ),
                const DevToolsButton(),
                const _AboutButton(),
              ],
            ),
            if (notSaved) ...[
              const SizedBox(height: Spacing.s),
              const Text(
                // The database could not be opened (main.dart).
                "Your routines and exercises can't be saved on this phone "
                'right now, so nothing you do will be kept after the app '
                'closes.',
                key: ValueKey('not_saved'),
              ),
            ],
            const SizedBox(height: Spacing.m),
            _WeekStrip(week: week),
            if (card != null) ...[
              const SizedBox(height: Spacing.m),
              _RoutineCard(content: content, card: card, now: now),
            ],
            if (presets.isNotEmpty) ...[
              const SizedBox(height: Spacing.l),
              const _SectionHeader(title: 'Presets'),
              const SizedBox(height: Spacing.s),
              _PresetRow(content: content, presets: presets),
            ],
            const SizedBox(height: Spacing.xs),
            _SectionHeader(
              title: 'My routines',
              action: _NewButton(
                onPressed: () => context.push<void>(Routes.newRoutine),
              ),
            ),
            const SizedBox(height: Spacing.xs),
            if (loaded && saved.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.s),
                child: Text(
                  'Routines you build show here.',
                  key: const ValueKey('no_routines'),
                  style: text.bodyMedium?.copyWith(color: secondary),
                ),
              ),
            for (final r in saved) ...[
              _RoutineRow(content: content, routine: r),
              const SizedBox(height: Spacing.s),
            ],
          ],
        ),
      ),
    );
  }

  /// The routine of the last run that ran a routine still stored or a
  /// preset still offered; with none, the first preset.
  static _CardRoutine? _cardRoutine(
    List<Routine> saved,
    List<Preset> presets,
    List<StoredRun> runs,
  ) {
    final byId = {for (final r in saved) r.id: r};
    final presetById = {for (final p in presets) p.id: p};
    final i = lastRoutineRun(
      [for (final r in runs) (routineId: r.routineId, presetId: r.presetId)],
      isRoutine: byId.containsKey,
      isPreset: presetById.containsKey,
    );
    if (i != null) {
      final run = runs[i];
      if (byId[run.routineId] case final routine?) {
        return (routine: routine, presetId: null, lastDone: run.startedAt);
      }
      if (presetById[run.presetId] case final preset?) {
        return (
          routine: preset.routine,
          presetId: preset.id,
          lastDone: run.startedAt,
        );
      }
    }
    if (presets.isEmpty) return null;
    final first = presets.first;
    return (routine: first.routine, presetId: first.id, lastDone: null);
  }
}

class _AboutButton extends StatelessWidget {
  const _AboutButton();

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    return IconButton(
      key: const ValueKey('open_about'),
      tooltip: 'About',
      style: IconButton.styleFrom(
        side: BorderSide(color: colors.line),
        foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
        minimumSize: const Size.square(Sizes.minTapTarget),
      ),
      icon: const Icon(Icons.info_outline, size: Sizes.icon),
      onPressed: () => context.push<void>(Routes.about),
    );
  }
}

/// Monday to Sunday: a day with a finished run is a filled blue circle,
/// today has a blue ring. Each day is read out on its own ("Thursday,
/// today, session done").
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.week});

  final WeekActivity week;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelMedium;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Grows with large text up to 44, but seven always fit the width.
        final size = MediaQuery.textScalerOf(
          context,
        ).scale(36).clamp(36.0, 44.0).clamp(0.0, constraints.maxWidth / 7);
        return Row(
          key: const ValueKey('week_strip'),
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < 7; i++)
              Semantics(
                key: ValueKey('week_day_$i'),
                container: true,
                label: [
                  weekdayNameText(i),
                  if (i == week.today) 'today',
                  if (week.done[i]) 'session done',
                ].join(', '),
                excludeSemantics: true,
                child: _Day(
                  letter: _letters[i],
                  done: week.done[i],
                  today: i == week.today,
                  size: size,
                  colors: colors,
                  scheme: scheme,
                  style: style,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.letter,
    required this.done,
    required this.today,
    required this.size,
    required this.colors,
    required this.scheme,
    required this.style,
  });

  final String letter;
  final bool done;
  final bool today;
  final double size;
  final CoachColors colors;
  final ColorScheme scheme;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final fg = done
        ? colors.onAccent
        : today
        ? colors.accent
        : scheme.onSurfaceVariant;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? colors.accent : colors.row,
        border: today
            ? Border.all(
                color: done ? colors.accentTint : colors.accent,
                width: 1.5,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Text(
          letter,
          maxLines: 1,
          style: style
              ?.copyWith(color: fg)
              .withWeight(today ? FontWeight.w600 : FontWeight.w400),
        ),
      ),
    );
  }
}

/// The routine card: last done (or "Preset"), the name, its size, a figure
/// of its first exercise, and Start, which goes to the first change-over
/// (R3).
class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.content,
    required this.card,
    required this.now,
  });

  final HomeContent content;
  final _CardRoutine card;

  /// The clock's time, for "Last done today".
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final text = Theme.of(context).textTheme;
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    final routine = card.routine;
    final first = content.exercises.exercises[routine.steps.first.exerciseId];
    final request = routineRunRequest(
      content,
      routine,
      presetId: card.presetId,
    );
    return Container(
      key: const ValueKey('routine_card'),
      padding: const EdgeInsets.fromLTRB(
        Spacing.screen,
        Spacing.l,
        Spacing.l,
        Spacing.l,
      ),
      decoration: BoxDecoration(
        color: colors.accentTint,
        borderRadius: BorderRadius.circular(Radii.large - 4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(switch (card.lastDone) {
                      final t? => lastDoneText(t, now),
                      null => 'Preset',
                    }, style: text.bodySmall?.copyWith(color: secondary)),
                    const SizedBox(height: Spacing.xs),
                    Text(
                      routine.name,
                      key: const ValueKey('routine_card_name'),
                      style: SerifText.of(context).nameMedium,
                    ),
                    const SizedBox(height: Spacing.s),
                    Text(
                      routineSizeText(routine),
                      style: text.bodyMedium?.copyWith(color: secondary),
                    ),
                  ],
                ),
              ),
              if (first != null) ...[
                const SizedBox(width: Spacing.l),
                ExcludeSemantics(
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Theme.of(context).colorScheme.surface,
                    ),
                    alignment: Alignment.center,
                    child: ExerciseFigure(exercise: first, size: 58),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: Spacing.m),
          PrimaryButton(
            key: const ValueKey('routine_card_start'),
            label: 'Start',
            icon: Icons.play_arrow,
            onPressed: request == null
                ? null
                : () => startRoutineRun(context, request),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    // As tall as a tap target only when it holds one.
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: action == null ? 0 : Sizes.minTapTarget,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.withWeight(FontWeight.w500),
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// "+ New": a blue-tinted pill.
class _NewButton extends StatelessWidget {
  const _NewButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    return TextButton.icon(
      key: const ValueKey('new_routine'),
      style: TextButton.styleFrom(
        backgroundColor: colors.accentTint,
        foregroundColor: colors.accent,
        minimumSize: const Size(Sizes.minTapTarget, Sizes.minTapTarget),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.fromLTRB(Spacing.s, 0, Spacing.m, 0),
      ),
      onPressed: onPressed,
      icon: const Icon(Icons.add, size: Sizes.icon),
      label: Semantics(
        label: 'New routine',
        excludeSemantics: true,
        child: const Text('New'),
      ),
    );
  }
}

/// The presets as a row of cards that scrolls sideways. Each starts its
/// preset; its pencil opens it in the builder (D62).
class _PresetRow extends StatelessWidget {
  const _PresetRow({required this.content, required this.presets});

  final HomeContent content;
  final List<Preset> presets;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const ValueKey('preset_row'),
      scrollDirection: Axis.horizontal,
      // To the screen's edge, as the mockup's row runs off it.
      clipBehavior: Clip.none,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, p) in presets.indexed) ...[
            if (i > 0) const SizedBox(width: Spacing.s),
            _PresetCard(content: content, preset: p),
          ],
        ],
      ),
    );
  }
}

/// A preset (D62, amending R4): a tap starts it as Home's routine card
/// does, through Ready for a preset of more than one step
/// ([startRoutineRun]); the pencil in its corner opens it in the builder,
/// where a change is saved as the user's own copy.
class _PresetCard extends StatelessWidget {
  const _PresetCard({required this.content, required this.preset});

  final HomeContent content;
  final Preset preset;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final theme = Theme.of(context);
    final routine = preset.routine;
    final first = content.exercises.exercises[routine.steps.first.exerciseId];
    final request = routineRunRequest(content, routine, presetId: preset.id);
    final card = Semantics(
      container: true,
      button: request != null,
      hint: request == null
          ? null
          : routine.steps.length > 1
          ? 'Opens the preset to start'
          : 'Starts the preset',
      child: Material(
        color: colors.row,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.row)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('preset_${preset.id}'),
          onTap: request == null
              ? null
              : () => startRoutineRun(context, request),
          child: Container(
            width: 148,
            constraints: const BoxConstraints(minHeight: 100),
            padding: const EdgeInsets.all(Spacing.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(Radii.tile),
                    ),
                    alignment: Alignment.center,
                    child: first == null
                        ? null
                        : ExerciseFigure(exercise: first, size: 34),
                  ),
                ),
                const SizedBox(height: Spacing.xs),
                Text(routine.name, style: SerifText.of(context).item),
                const SizedBox(height: 2),
                Text(
                  routineSizeText(routine),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // Over the card's top-right corner, beside the figure tile: the card
    // keeps its size, so Home still fits one screen (R4).
    return Stack(
      children: [
        card,
        PositionedDirectional(
          top: 0,
          end: 0,
          child: IconButton(
            key: ValueKey('preset_edit_${preset.id}'),
            tooltip: 'Edit ${routine.name}',
            style: IconButton.styleFrom(
              foregroundColor: theme.colorScheme.onSurfaceVariant,
              minimumSize: const Size.square(Sizes.minTapTarget),
            ),
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: () => context.push<void>(Routes.preset(preset.id)),
          ),
        ),
      ],
    );
  }
}

/// One of the user's routines: opens in the builder.
class _RoutineRow extends StatelessWidget {
  const _RoutineRow({required this.content, required this.routine});

  final HomeContent content;
  final Routine routine;

  @override
  Widget build(BuildContext context) {
    final first = content.exercises.exercises[routine.steps.first.exerciseId];
    final names = [
      for (final s in routine.steps)
        content.catalogue.exercises[s.exerciseId]?.name ?? s.exerciseId,
    ];
    return FigureListRow(
      key: ValueKey('routine_${routine.id}'),
      title: routine.name,
      subtitle: routineExercisesText(names),
      figure: first == null ? null : ExerciseFigure(exercise: first, size: 44),
      semanticsHint: 'Opens the routine',
      onTap: () => context.push<void>(Routes.routine(routine.id)),
    );
  }
}
