import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/accessible_layout.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/app_sheet.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/list_row.dart';
import '../home/content_screens.dart';
import '../home/exercise_text.dart';
import '../voice/voice_switch.dart';
import 'demonstration.dart';
import 'demonstration_circle.dart';
import 'dose_sheet.dart';
import 'dose_text.dart';

/// One exercise before coaching (D42, D51, D52, `ExerciseDetail.html`):
/// back and pause-demonstration buttons; a card with the name, camera view
/// and body part, and the demonstration in a tinted circle; Phone, Works
/// and Watches for; the dose with Change (the dose sheet); "Setup and how
/// it's coached" (setup steps and learn note); the stop note, always
/// visible (HO-2, D30); and Start (RO-1).
///
/// The dose starts at [defaultDose] (the catalogue default). A dose set
/// here is used for the run Start opens, and is not stored; Reset in the
/// sheet goes back to the default.
///
/// The router opens it only for a library exercise with coaching data
/// (D16), so [catalogue] and [exercise] are that exercise's.
class ExerciseScreen extends ConsumerStatefulWidget {
  const ExerciseScreen({
    super.key,
    required this.catalogue,
    required this.exercise,
    required this.bodyPart,
    required this.defaultDose,
    this.showPlaceholderBanner = false,
    this.onAddToRoutine,
  });

  /// Name and default dose (exercise catalogue).
  final CatalogueExercise catalogue;

  /// Coaching data: camera view, setup steps, learn note.
  final ExerciseDefinition exercise;

  /// The body part it is listed under, e.g. "Hips and legs".
  final String bodyPart;

  /// `Dose.defaultFor` the catalogue entry.
  final Dose defaultDose;

  /// The content is a placeholder, allowed only in a debug build (D19).
  final bool showPlaceholderBanner;

  /// Add to routine (R4): called with the dose shown. No button when null.
  final void Function(Dose dose)? onAddToRoutine;

  @override
  ConsumerState<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends ConsumerState<ExerciseScreen> {
  /// A coaching route is open; a second tap on Start (before the first push
  /// has shown) must not open another on top of it.
  var _coaching = false;

  late Dose _dose = widget.defaultDose;

  /// The user's Play (true) or Pause (false) for the demonstration; null
  /// until they tap.
  bool? _demoChoice;

  String get _id => widget.catalogue.id;
  bool get _perSide => widget.catalogue.dosage.perSide;

  Future<void> _start() async {
    if (_coaching) return;
    _coaching = true;
    try {
      // The coaching screen shows the camera-privacy note (ON-3) and asks
      // for camera access (ON-4) when it first needs the camera.
      await context.push<void>(Routes.coach(_id), extra: _dose);
    } finally {
      _coaching = false;
    }
  }

  Future<void> _changeDose() async {
    final result = await showDoseSheet(
      context: context,
      exerciseName: widget.catalogue.name,
      initial: _dose,
      defaultDose: widget.defaultDose,
    );
    if (result case DoseChosen(:final dose) when mounted) {
      setState(() => _dose = dose);
    }
  }

  void _openSetup() => showAppSheet<void>(
    context: context,
    builder: (context) => AppSheet(
      key: const ValueKey('setup_sheet'),
      title: "Setup and how it's coached",
      primaryLabel: 'Done',
      onPrimary: () => Navigator.of(context).pop(),
      child: _SetupAndLearn(exercise: widget.exercise),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final learn = widget.exercise.learn!;
    // Nothing while it loads or if there is none; never blocks Start (M12).
    final clip = ref.watch(demonstrationProvider(_id)).value;
    final scrollActions = actionsScrollWithContent(context);
    final playing = DemonstrationCircle.isPlaying(context, _demoChoice);

    final actions = _Actions(
      onStart: _start,
      onAddToRoutine: widget.onAddToRoutine == null
          ? null
          : () => widget.onAddToRoutine!(_dose),
      stacked: scrollActions,
    );

    return Scaffold(
      backgroundColor: colors.detailPage,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showPlaceholderBanner) const PlaceholderContentBanner(),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.l,
                Spacing.s,
                Spacing.l,
                0,
              ),
              child: Row(
                children: [
                  BackButton(
                    key: const ValueKey('exercise_back'),
                    style: _circleStyle(context),
                  ),
                  const Spacer(),
                  // D58 (amended 11 Dec): voice commands can be turned on
                  // again before a run, not only on the pause sheet.
                  VoiceCommandsButton(style: _circleStyle(context)),
                  if (clip != null) ...[
                    const SizedBox(width: Spacing.s),
                    _CircleButton(
                      key: const ValueKey('demonstration_play_pause'),
                      icon: playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      tooltip: playing
                          ? 'Pause demonstration'
                          : 'Play demonstration',
                      onPressed: () => setState(() => _demoChoice = !playing),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  Spacing.m,
                  Spacing.l,
                  Spacing.l,
                ),
                children: [
                  _HeaderCard(
                    name: widget.catalogue.name,
                    detail:
                        '${cameraViewText(widget.exercise.cameraView)}'
                        ' · ${widget.bodyPart}',
                    figure: clip == null
                        ? null
                        : DemonstrationCircle(
                            clip: clip,
                            exercise: widget.exercise,
                            size:
                                MediaQuery.sizeOf(context).width >=
                                    Sizes.regularPhoneWidth
                                ? 132
                                : 108,
                            choice: _demoChoice,
                          ),
                    stacked: scrollActions,
                  ),
                  const SizedBox(height: Spacing.s),
                  _WhiteCard(
                    child: Column(
                      children: [
                        _InfoRow(
                          label: 'Phone',
                          value: phoneText(widget.exercise.cameraView),
                          stacked: scrollActions,
                        ),
                        _InfoRow(
                          label: 'Works',
                          value: learn.works.join(', '),
                          stacked: scrollActions,
                          divider: true,
                        ),
                        if (learn.mistakes.isNotEmpty)
                          _InfoRow(
                            label: 'Watches for',
                            value: [
                              for (final m in learn.mistakes) m.text,
                            ].join(', '),
                            stacked: scrollActions,
                            divider: true,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Spacing.s),
                  _DoseCard(
                    dose: _dose,
                    perSide: _perSide,
                    onChange: _changeDose,
                  ),
                  const SizedBox(height: Spacing.s),
                  _WhiteRow(
                    key: const ValueKey('open_setup'),
                    label: "Setup and how it's coached",
                    onTap: _openSetup,
                  ),
                  const SizedBox(height: Spacing.l),
                  // D30, HO-2: always visible, never collapsed (CLAUDE.md
                  // hard rule, visual spec principle 5).
                  Semantics(
                    container: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.xs,
                      ),
                      child: Text(
                        learn.stop,
                        key: const ValueKey('stop_note'),
                        style: SerifText.of(context).note,
                      ),
                    ),
                  ),
                  if (scrollActions) ...[
                    const SizedBox(height: Spacing.xl),
                    actions,
                  ],
                ],
              ),
            ),
            if (!scrollActions)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.l,
                  Spacing.s,
                  Spacing.l,
                  Spacing.l,
                ),
                child: actions,
              ),
          ],
        ),
      ),
    );
  }
}

/// Where the phone goes, by camera view (PP-1): the distance is in the
/// setup steps.
String phoneText(CameraView view) => switch (view) {
  CameraView.front => 'Facing you',
  CameraView.side => 'Side-on to you',
};

class _Actions extends StatelessWidget {
  const _Actions({
    required this.onStart,
    required this.onAddToRoutine,
    required this.stacked,
  });

  final VoidCallback onStart;
  final VoidCallback? onAddToRoutine;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final start = PrimaryButton(
      key: const ValueKey('start_exercise'),
      label: 'Start',
      icon: Icons.play_arrow,
      onPressed: onStart,
    );
    final add = onAddToRoutine;
    if (add == null) return start;
    final addButton = SecondaryButton(
      key: const ValueKey('add_to_routine'),
      label: 'Add to routine',
      onPressed: add,
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          start,
          const SizedBox(height: Spacing.s),
          addButton,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: addButton),
        const SizedBox(width: Spacing.s),
        Expanded(child: start),
      ],
    );
  }
}

/// The pause-demonstration button: [_circleStyle].
class _CircleButton extends StatelessWidget {
  const _CircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 22),
      style: _circleStyle(context),
    );
  }
}

/// A 44 pt white round button on the detail page; its tap area is padded
/// to the 48 pt target.
ButtonStyle _circleStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return IconButton.styleFrom(
    fixedSize: const Size(44, 44),
    minimumSize: const Size(44, 44),
    tapTargetSize: MaterialTapTargetSize.padded,
    backgroundColor: scheme.surface,
    foregroundColor: scheme.onSurface,
    shape: const CircleBorder(),
  );
}

class _WhiteCard extends StatelessWidget {
  const _WhiteCard({required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(Radii.card),
    ),
    child: Padding(
      padding:
          padding ??
          const EdgeInsets.symmetric(
            horizontal: Spacing.l,
            vertical: Spacing.xs,
          ),
      child: child,
    ),
  );
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.name,
    required this.detail,
    required this.figure,
    required this.stacked,
  });

  final String name;
  final String detail;
  final Widget? figure;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(name, style: SerifText.of(context).nameLarge),
        ),
        const SizedBox(height: Spacing.xs),
        // Its own item, so it is read after the name above it.
        Semantics(
          container: true,
          child: Text(
            detail,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
    final f = figure;
    return Container(
      decoration: BoxDecoration(
        color: CoachColors.of(context).accentTint,
        borderRadius: BorderRadius.circular(Radii.large),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.l,
        vertical: Spacing.m,
      ),
      child: f == null
          ? SizedBox(width: double.infinity, child: title)
          : stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                const SizedBox(height: Spacing.l),
                Center(child: f),
              ],
            )
          : Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: Spacing.m),
                f,
              ],
            ),
    );
  }
}

/// A label and its value: side by side, or stacked at large text sizes.
/// Read as one item.
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    required this.stacked,
    this.divider = false,
  });

  final String label;
  final String value;
  final bool stacked;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CoachColors.of(context);
    final labelText = Text(
      label,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontSize: 14,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    final valueStyle = theme.textTheme.bodyMedium
        ?.copyWith(fontSize: 14)
        .withWeight(FontWeight.w500);
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: Sizes.minTapTarget),
        decoration: divider
            ? BoxDecoration(
                border: Border(top: BorderSide(color: colors.divider)),
              )
            : null,
        padding: const EdgeInsets.symmetric(vertical: Spacing.s),
        alignment: Alignment.centerLeft,
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  labelText,
                  Text(value, style: valueStyle),
                ],
              )
            : Row(
                children: [
                  labelText,
                  const SizedBox(width: Spacing.l),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.right,
                      style: valueStyle,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _DoseCard extends StatelessWidget {
  const _DoseCard({
    required this.dose,
    required this.perSide,
    required this.onChange,
  });

  final Dose dose;
  final bool perSide;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CoachColors.of(context);
    return _WhiteCard(
      padding: const EdgeInsets.fromLTRB(
        Spacing.l,
        Spacing.m,
        Spacing.m,
        Spacing.m,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Spacing.m,
        runSpacing: Spacing.s,
        children: [
          Semantics(
            container: true,
            label:
                'Dose, '
                '${doseSpokenText(dose, perSide: perSide, withRest: true)}',
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Dose',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    doseText(dose, perSide: perSide, withRest: true),
                    key: const ValueKey('dose_line'),
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('dose_change'),
            onPressed: onChange,
            style: TextButton.styleFrom(
              backgroundColor: colors.accentTint,
              foregroundColor: colors.accent,
              padding: const EdgeInsets.symmetric(horizontal: Spacing.l),
            ),
            child: Semantics(
              label: 'Change dose',
              excludeSemantics: true,
              child: const Text('Change'),
            ),
          ),
        ],
      ),
    );
  }
}

/// A white row with a chevron that opens something.
class _WhiteRow extends StatelessWidget {
  const _WhiteRow({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      button: true,
      child: Material(
        color: theme.colorScheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.row)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.l,
                Spacing.s,
                Spacing.m,
                Spacing.s,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodyMedium?.withWeight(
                        FontWeight.w600,
                      ),
                    ),
                  ),
                  const ChevronCircle(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The setup steps and the learn note, in the "Setup and how it's coached"
/// sheet.
class _SetupAndLearn extends StatelessWidget {
  const _SetupAndLearn({required this.exercise});

  final ExerciseDefinition exercise;

  @override
  Widget build(BuildContext context) {
    final setup = exercise.setup;
    final learn = exercise.learn!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionHeading('How to set up'),
        for (final (i, step) in setup.stepsFor(setup.nearSide).indexed)
          _Numbered(i + 1, step),
        const SizedBox(height: Spacing.l),
        const _SectionHeading('What it works'),
        for (final w in learn.works) _Listed(w),
        if (learn.mistakes.isNotEmpty) ...[
          const SizedBox(height: Spacing.l),
          const _SectionHeading('What the cues watch for'),
          for (final m in learn.mistakes) _Listed(m.text),
        ],
        const SizedBox(height: Spacing.l),
        Text(
          'The figure is drawn from one recorded rep.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Spacing.s),
    child: Semantics(
      container: true,
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    ),
  );
}

/// A setup step: "1." then the text, read as one item.
class _Numbered extends StatelessWidget {
  const _Numbered(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: Spacing.s),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: Spacing.s),
              child: Text('$number.', style: style),
            ),
            Expanded(child: Text(text, style: style)),
          ],
        ),
      ),
    );
  }
}

/// A short phrase in a list, with a bullet that screen readers skip.
class _Listed extends StatelessWidget {
  const _Listed(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Text('•  ', style: style)),
          Expanded(child: Text(text, style: style)),
        ],
      ),
    );
  }
}
