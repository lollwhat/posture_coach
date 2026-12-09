import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/accessible_layout.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/app_dialog.dart';
import '../../app/widgets/buttons.dart';
import '../exercise/dose_sheet.dart';
import '../exercise/dose_text.dart';
import '../exercise/exercise_figure.dart';
import '../history/history_providers.dart';
import '../home/home_text.dart';
import 'routine_start.dart';

/// Keeps a name to [max] runes, as [Routine] counts them.
class _RuneLimit extends TextInputFormatter {
  _RuneLimit(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.text.runes.length <= max ? newValue : oldValue;
}

/// What the builder opens on (R4).
sealed class BuilderSubject {
  const BuilderSubject();
}

/// A new, empty routine.
final class NewRoutine extends BuilderSubject {
  const NewRoutine();
}

/// One of the user's stored routines: it can be started, changed or
/// deleted.
final class SavedRoutine extends BuilderSubject {
  const SavedRoutine(this.routine);

  final Routine routine;
}

/// A preset: it can be started as it is; a change is saved as a copy of
/// the user's own (RO-3).
final class PresetRoutine extends BuilderSubject {
  const PresetRoutine(this.preset);

  final Preset preset;
}

/// The routine builder (R4, `RoutineBuilder.html`): the name, the steps
/// grouped by camera view with a "Then turn …" line where the view changes
/// (`stepViewChanges`), each step's dose (the shared dose sheet, with
/// Remove from routine), Add exercise (the Exercises tab in pick mode) and
/// Save routine.
///
/// With no unsaved change, a stored routine or a preset shows Start, which
/// goes to the first change-over (R3); once something changes the button
/// is Save routine, which saves and returns to Home (developer's decision,
/// 8 Dec). Nothing unsaved ever runs. Cancel with unsaved changes, and
/// Delete, ask first.
///
/// Doses come from the user within [DoseLimits] (D52); the builder never
/// suggests one beyond the catalogue default.
class RoutineBuilderScreen extends ConsumerStatefulWidget {
  const RoutineBuilderScreen({
    super.key,
    required this.content,
    required this.subject,
  });

  final HomeContent content;
  final BuilderSubject subject;

  @override
  ConsumerState<RoutineBuilderScreen> createState() =>
      _RoutineBuilderScreenState();
}

class _RoutineBuilderScreenState extends ConsumerState<RoutineBuilderScreen> {
  late final RoutineDraft _initial = switch (widget.subject) {
    NewRoutine() => RoutineDraft.empty(),
    SavedRoutine(:final routine) => RoutineDraft.of(routine),
    PresetRoutine(:final preset) => RoutineDraft.copyOf(
      preset.id,
      preset.routine,
    ),
  };
  late RoutineDraft _draft = _initial;
  late final _name = TextEditingController(text: _initial.name);

  /// One key per step, moved with it, so a dragged row keeps its state.
  late final List<int> _keys = [
    for (var i = 0; i < _initial.steps.length; i++) i,
  ];
  late int _nextKey = _initial.steps.length;

  var _busy = false;

  bool get _dirty => _draft.differsFrom(_initial);

  bool get _isNew => widget.subject is NewRoutine;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  CatalogueExercise _catalogue(String id) =>
      widget.content.catalogue.exercises[id]!;

  ExerciseDefinition _exercise(String id) =>
      widget.content.exercises.exercises[id]!;

  Dose _defaultDose(String id) =>
      Dose.defaultFor(_catalogue(id), widget.content.catalogue.timing);

  Future<void> _add() async {
    final id = await context.push<String>(Routes.pickExercise);
    if (id == null || !mounted || !_draft.canAdd) return;
    setState(() {
      _draft = _draft.add(id, _defaultDose(id));
      _keys.add(_nextKey++);
    });
  }

  Future<void> _editDose(int index) async {
    final step = _draft.steps[index];
    final result = await showDoseSheet(
      context: context,
      exerciseName: _catalogue(step.exerciseId).name,
      initial: step.dose,
      defaultDose: _defaultDose(step.exerciseId),
      removeLabel: 'Remove from routine',
    );
    if (!mounted) return;
    switch (result) {
      case DoseChosen(:final dose):
        setState(() => _draft = _draft.withDose(index, dose));
      case DoseRemoved():
        setState(() {
          _draft = _draft.remove(index);
          _keys.removeAt(index);
        });
      case null:
    }
  }

  void _reorder(int from, int target) {
    if (target == from) return;
    setState(() {
      _draft = _draft.move(from, target);
      _keys.insert(target, _keys.removeAt(from));
    });
  }

  Future<void> _save() async {
    if (!_draft.canSave || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(routineRepositoryProvider)
          .save(_draft.toRoutine(), ref.read(clockProvider)());
      ref.invalidate(savedRoutinesProvider);
      if (mounted) context.pop();
    } on Object catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Your routine couldn't be saved. Please try again."),
        ),
      );
    }
  }

  void _start() {
    final (routine, presetId) = switch (widget.subject) {
      SavedRoutine(:final routine) => (routine, null),
      PresetRoutine(:final preset) => (preset.routine, preset.id),
      NewRoutine() => throw StateError('A new routine is saved first'),
    };
    final request = routineRunRequest(
      widget.content,
      routine,
      presetId: presetId,
    );
    if (request != null) context.push<void>(Routes.run, extra: request);
  }

  Future<void> _delete() async {
    final subject = widget.subject;
    if (subject is! SavedRoutine) return;
    final confirmed = await showAppDialog(
      context,
      title: 'Delete this routine?',
      message:
          'Its past runs stay in History. The routine itself cannot be '
          'brought back.',
      confirmLabel: 'Delete routine',
    );
    if (!confirmed || !mounted) return;
    try {
      final repository = ref.read(routineRepositoryProvider);
      final container = ProviderScope.containerOf(context, listen: false);
      await repository.delete(subject.routine.id);
      // The screen may have been swiped away meanwhile: refresh anyway.
      container.invalidate(savedRoutinesProvider);
      if (mounted) context.pop();
    } on Object catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Your routine couldn't be deleted. Please try again."),
        ),
      );
    }
  }

  /// Leaves, after asking if there are unsaved changes.
  Future<void> _cancel() async {
    if (_dirty) {
      final discard = await showAppDialog(
        context,
        title: 'Discard your changes?',
        message: 'The changes you made here will not be saved.',
        confirmLabel: 'Discard changes',
      );
      if (!discard || !mounted) return;
    }
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    final steps = _draft.steps;
    final changes = stepViewChanges(
      steps,
      (id) => _exercise(id).cameraView,
    ).toSet();
    final scrollActions = actionsScrollWithContent(context);
    final actions = _Actions(
      hint: _hint(),
      label: _showStart ? 'Start' : 'Save routine',
      icon: _showStart ? Icons.play_arrow : null,
      onPressed: _busy
          ? null
          : _showStart
          ? _start
          : (_draft.canSave ? _save : null),
    );

    final header = Column(
      key: const ValueKey('builder_header'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Spacing.l),
        TextField(
          key: const ValueKey('routine_name'),
          controller: _name,
          style: SerifText.of(context).nameSmall,
          textCapitalization: TextCapitalization.sentences,
          // Counted as Routine counts it (runes), so a name the field takes
          // can always be saved.
          inputFormatters: [_RuneLimit(Routine.maxNameLength)],
          decoration: const InputDecoration(
            labelText: 'Name',
            floatingLabelBehavior: FloatingLabelBehavior.always,
            border: UnderlineInputBorder(),
            enabledBorder: UnderlineInputBorder(),
            filled: false,
            contentPadding: EdgeInsets.symmetric(vertical: Spacing.s),
          ),
          onChanged: (v) => setState(() => _draft = _draft.withName(v)),
        ),
        const SizedBox(height: Spacing.xl),
        if (steps.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.m),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: Spacing.s,
              children: [
                Text(
                  _viewLabel(_exercise(steps.first.exerciseId).cameraView),
                  style: text.bodySmall?.copyWith(color: secondary),
                ),
                Text(
                  routineSizeText(Routine(name: 'size', steps: steps)),
                  key: const ValueKey('builder_size'),
                  style: text.bodySmall?.copyWith(color: secondary),
                ),
              ],
            ),
          ),
      ],
    );

    final footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AddExerciseButton(
          onPressed: _draft.canAdd ? _add : null,
          full: !_draft.canAdd,
        ),
        if (scrollActions) ...[const SizedBox(height: Spacing.xl), actions],
        const SizedBox(height: Spacing.xl),
      ],
    );

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _TopBar(
                title: switch (widget.subject) {
                  NewRoutine() => 'New routine',
                  SavedRoutine() => 'Edit routine',
                  PresetRoutine() => 'Preset',
                },
                onCancel: _cancel,
                onDelete: widget.subject is SavedRoutine ? _delete : null,
              ),
              Expanded(
                child: ReorderableListView.builder(
                  key: const ValueKey('builder_list'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.screen,
                  ),
                  buildDefaultDragHandles: false,
                  header: header,
                  footer: footer,
                  itemCount: steps.length,
                  onReorderItem: _reorder,
                  itemBuilder: (context, i) {
                    final step = steps[i];
                    return Padding(
                      key: ValueKey('step_key_${_keys[i]}'),
                      padding: const EdgeInsets.only(bottom: Spacing.s),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (changes.contains(i))
                            _TurnLine(
                              view: _exercise(step.exerciseId).cameraView,
                            ),
                          _StepRow(
                            key: ValueKey('step_$i'),
                            index: i,
                            name: _catalogue(step.exerciseId).name,
                            dose: doseText(
                              step.dose,
                              perSide: _catalogue(
                                step.exerciseId,
                              ).dosage.perSide,
                              withRest: true,
                            ),
                            doseSpoken: doseSpokenText(
                              step.dose,
                              perSide: _catalogue(
                                step.exerciseId,
                              ).dosage.perSide,
                              withRest: true,
                            ),
                            exercise: _exercise(step.exerciseId),
                            onTap: () => _editDose(i),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              if (!scrollActions)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.screen,
                    Spacing.m,
                    Spacing.screen,
                    Spacing.l,
                  ),
                  child: actions,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Start shows for a stored routine or a preset with nothing changed.
  bool get _showStart => !_isNew && !_dirty;

  String _hint() {
    if (_draft.steps.isEmpty) return 'Add the exercises of your plan';
    if (!_draft.nameAllowed) return 'Name your routine to save it';
    if (_showStart && widget.subject is PresetRoutine) {
      return 'Change anything to save your own copy';
    }
    return 'Tap an exercise to change its sets, reps and rest';
  }

  static String _viewLabel(CameraView view) => switch (view) {
    CameraView.front => 'Facing the phone',
    CameraView.side => 'Side-on to the phone',
  };
}

/// Cancel, the title and, for a stored routine, Delete. At large text the
/// title moves under the buttons, so neither is squeezed (NF-8).
class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.onCancel, this.onDelete});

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
class _TurnLine extends StatelessWidget {
  const _TurnLine({required this.view});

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

/// One step: drag handle, figure tile, name and dose, chevron. Tapping it
/// opens the dose sheet.
class _StepRow extends StatelessWidget {
  const _StepRow({
    super.key,
    required this.index,
    required this.name,
    required this.dose,
    required this.doseSpoken,
    required this.exercise,
    required this.onTap,
  });

  final int index;
  final String name;
  final String dose;
  final String doseSpoken;
  final ExerciseDefinition exercise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final theme = Theme.of(context);
    // One button for screen readers: the name and the dose in words. Moving
    // it is offered by the list's own Move up / Move down actions.
    return Semantics(
      container: true,
      button: true,
      label: '$name, $doseSpoken',
      hint: 'Changes the dose',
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

/// "+ Add exercise", outlined in the accent; disabled at the step limit.
class _AddExerciseButton extends StatelessWidget {
  const _AddExerciseButton({required this.onPressed, required this.full});

  final VoidCallback? onPressed;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final theme = Theme.of(context);
    final fg = onPressed == null
        ? theme.colorScheme.onSurfaceVariant
        : colors.accent;
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.s),
      child: OutlinedButton(
        key: const ValueKey('add_exercise'),
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          side: BorderSide(color: fg),
          minimumSize: const Size.fromHeight(64),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(Radii.row)),
          ),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(
            horizontal: Spacing.m,
            vertical: Spacing.s,
          ),
        ),
        onPressed: onPressed,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.accentTint,
                borderRadius: BorderRadius.circular(Radii.tile),
              ),
              child: Icon(Icons.add, size: Sizes.icon, color: fg),
            ),
            const SizedBox(width: Spacing.m),
            Expanded(
              child: Text(
                full
                    ? 'A routine has up to ${Routine.maxSteps} exercises'
                    : 'Add exercise',
                style: theme.textTheme.labelLarge?.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The hint line and the main button (Save routine or Start).
class _Actions extends StatelessWidget {
  const _Actions({
    required this.hint,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String hint;
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          hint,
          key: const ValueKey('builder_hint'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Spacing.m),
        PrimaryButton(
          key: const ValueKey('builder_primary'),
          label: label,
          icon: icon,
          onPressed: onPressed,
        ),
      ],
    );
  }
}
