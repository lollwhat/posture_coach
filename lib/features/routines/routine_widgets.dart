/// The pieces the routine builder (R4) and Ready (R7) share.
library;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../exercise/exercise_figure.dart';

/// Where the user stands for [view]: the line above a routine's first
/// step.
String viewLabel(CameraView view) => switch (view) {
  CameraView.front => 'Facing the phone',
  CameraView.side => 'Side-on to the phone',
};

/// Cancel, the title and, for a stored routine in the builder, Delete. At
/// large text the title moves under the buttons, so neither is squeezed
/// (NF-8).
class RoutineTopBar extends StatelessWidget {
  const RoutineTopBar({
    super.key,
    required this.title,
    required this.onCancel,
    this.onDelete,
  });

  final String title;
  final VoidCallback onCancel;
  final VoidCallback? onDelete;

  /// Room for Cancel or Delete on each side, so the title stays centred.
  static const _side = 96.0;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    final cancel = TextButton(
      key: const ValueKey('builder_cancel'),
      style: TextButton.styleFrom(foregroundColor: secondary),
      onPressed: onCancel,
      child: const Text('Cancel'),
    );
    final delete = onDelete == null
        ? null
        : TextButton(
            key: const ValueKey('builder_delete'),
            style: TextButton.styleFrom(foregroundColor: secondary),
            onPressed: onDelete,
            child: const Text('Delete'),
          );
    if (actionsScrollWithContent(context)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(Spacing.s, Spacing.s, Spacing.s, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [cancel, ?delete],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.m),
              child: ScreenHeading(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.s, Spacing.s, Spacing.s, 0),
      child: Row(
        children: [
          SizedBox(
            width: _side,
            child: Align(alignment: Alignment.centerLeft, child: cancel),
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Center(child: AppBarTitle(title)),
            ),
          ),
          SizedBox(
            width: _side,
            child: delete == null
                ? null
                : Align(alignment: Alignment.centerRight, child: delete),
          ),
        ],
      ),
    );
  }
}

/// "Then turn side-on" or "Then face the phone": the camera view changes
/// before this step (R3's turn card shows here during the run).
class TurnLine extends StatelessWidget {
  const TurnLine({super.key, required this.view});

  final CameraView view;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    // Its own item: read before the step, not as part of it.
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.only(top: Spacing.l, bottom: Spacing.m),
        child: Row(
          children: [
            Icon(Icons.sync, size: 16, color: colors.accent),
            const SizedBox(width: Spacing.s),
            Expanded(
              child: Text(
                switch (view) {
                  CameraView.side => 'Then turn side-on',
                  CameraView.front => 'Then face the phone',
                },
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One step of a routine: drag handle, figure tile, name and dose. With
/// [onTap] (the builder) it is a button with a chevron that opens the dose
/// sheet; without (Ready, R7) it can only be dragged.
class StepRow extends StatelessWidget {
  const StepRow({
    super.key,
    required this.index,
    required this.name,
    required this.dose,
    required this.doseSpoken,
    required this.exercise,
    this.onTap,
  });

  final int index;
  final String name;
  final String dose;
  final String doseSpoken;
  final ExerciseDefinition exercise;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final theme = Theme.of(context);
    // One item for screen readers (a button when it can be tapped): the
    // name and the dose in words. Moving it is offered by the list's own
    // Move up / Move down actions.
    return Semantics(
      container: true,
      button: onTap != null,
      label: '$name, $doseSpoken',
      hint: onTap == null ? null : 'Changes the dose',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.row,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.row)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: ExcludeSemantics(
                    child: SizedBox(
                      width: 40,
                      height: Sizes.minTapTarget,
                      child: Icon(
                        Icons.drag_indicator,
                        size: Sizes.icon,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                ExcludeSemantics(
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(Radii.tile),
                    ),
                    alignment: Alignment.center,
                    child: ExerciseFigure(exercise: exercise, size: 34),
                  ),
                ),
                const SizedBox(width: Spacing.m),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Spacing.m),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: SerifText.of(context).item),
                        const SizedBox(height: 2),
                        Text(
                          dose,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: Spacing.s),
                if (onTap != null)
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right,
                      size: Sizes.icon,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(width: Spacing.m),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
