import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/accessible_layout.dart';
import '../../app/routes.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../exercise/dose_text.dart';
import '../history/history_providers.dart';
import '../home/home_text.dart';
import '../voice/voice_switch.dart';
import 'routine_widgets.dart';
import 'run_controller.dart';

/// Ready (R7): a routine's steps with drag handles and Start, between
/// Home's routine card or the builder's Start and the first change-over
/// (R3). Only routines of more than one step come here
/// (`startRoutineRun`).
///
/// A changed order is used for this run. "Save this order", off by
/// default, writes it back to the stored routine when Start is tapped; a
/// preset never changes (RO-3), so for a preset there is no switch, only a
/// note on how to keep an order (developer's decision, 9 Dec). If the
/// order cannot be saved the run does not start, so it never runs in an
/// order the user meant to keep but did not.
///
/// Doses are not changed here (D52): that is the builder's job.
class RoutineReadyScreen extends ConsumerStatefulWidget {
  const RoutineReadyScreen({super.key, required this.request});

  final RoutineRunRequest request;

  @override
  ConsumerState<RoutineReadyScreen> createState() => _RoutineReadyScreenState();
}

class _RoutineReadyScreenState extends ConsumerState<RoutineReadyScreen> {
  Routine get _routine => widget.request.routine;

  /// A preset, or anything not stored: its order can only be used for
  /// this run.
  bool get _canSave =>
      !_routine.isPreset && widget.request.presetId == null && _routine.id > 0;

  late final RoutineDraft _initial = _routine.isPreset
      ? RoutineDraft.copyOf(widget.request.presetId ?? '', _routine)
      : RoutineDraft.of(_routine);
  late RoutineDraft _draft = _initial;

  /// One key per step, moved with it, so a dragged row keeps its state.
  late final List<int> _keys = [
    for (var i = 0; i < _initial.steps.length; i++) i,
  ];

  /// Each step's library exercise, by exercise id.
  late final Map<String, RunExercise> _exercises = {
    for (final e in widget.request.exercises) e.catalogue.id: e,
  };

  var _saveOrder = false;
  var _busy = false;

  void _reorder(int from, int target) {
    if (target == from) return;
    setState(() {
      _draft = _draft.move(from, target);
      _keys.insert(target, _keys.removeAt(from));
    });
  }

  Future<void> _start() async {
    if (_busy) return;
    final changed = _draft.differsFrom(_initial);
    final routine = changed ? _routine.copyWith(steps: _draft.steps) : _routine;
    if (changed && _saveOrder && _canSave) {
      setState(() => _busy = true);
      try {
        await ref
            .read(routineRepositoryProvider)
            .save(routine, ref.read(clockProvider)());
        ref.invalidate(savedRoutinesProvider);
      } on Object catch (_) {
        if (!mounted) return;
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("The order couldn't be saved. Please try again."),
          ),
        );
        return;
      }
      if (!mounted) return;
    }
    // A second tap must not push the run twice.
    _busy = true;
    final request = RoutineRunRequest(
      routine: routine,
      exercises: [for (final s in routine.steps) _exercises[s.exerciseId]!],
      presetId: widget.request.presetId,
    );
    // The run takes Ready's place: when it ends it goes home (R3), and
    // back from the run never returns here.
    context.pushReplacement(Routes.run, extra: request);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    final steps = _draft.steps;
    ExerciseDefinition exercise(String id) => _exercises[id]!.exercise;
    CatalogueExercise catalogue(String id) => _exercises[id]!.catalogue;
    final changes = stepViewChanges(
      steps,
      (id) => exercise(id).cameraView,
    ).toSet();
    final scrollActions = actionsScrollWithContent(context);

    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_canSave)
          SwitchListTile(
            key: const ValueKey('ready_save_order'),
            contentPadding: EdgeInsets.zero,
            title: Text('Save this order', style: text.titleMedium),
            subtitle: Text(
              'Use it next time too',
              style: text.bodySmall?.copyWith(color: secondary),
            ),
            value: _saveOrder,
            onChanged: _busy ? null : (v) => setState(() => _saveOrder = v),
          )
        else
          Text(
            'This order is for this run only. To keep a new order, edit '
            'the preset on Home to save your own copy.',
            key: const ValueKey('ready_preset_note'),
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: secondary),
          ),
        const SizedBox(height: Spacing.m),
        PrimaryButton(
          key: const ValueKey('ready_start'),
          label: 'Start',
          icon: Icons.play_arrow,
          onPressed: _busy ? null : _start,
        ),
      ],
    );

    final header = Column(
      key: const ValueKey('ready_header'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Spacing.l),
        Text(_routine.name, style: SerifText.of(context).nameLarge),
        const SizedBox(height: Spacing.xs),
        Text(
          routineSizeText(_routine),
          style: text.bodyMedium
              ?.copyWith(color: CoachColors.of(context).accent)
              .withWeight(FontWeight.w600),
        ),
        const SizedBox(height: Spacing.l),
        Text(
          'Drag to change the order for this run',
          key: const ValueKey('ready_hint'),
          style: text.bodySmall?.copyWith(color: secondary),
        ),
        const SizedBox(height: Spacing.m),
        Text(
          viewLabel(exercise(steps.first.exerciseId).cameraView),
          style: text.bodySmall?.withWeight(FontWeight.w700),
        ),
        const SizedBox(height: Spacing.m),
      ],
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            RoutineTopBar(
              key: const ValueKey('ready_top_bar'),
              title: 'Ready',
              onCancel: () => context.pop(),
            ),
            Expanded(
              child: ReorderableListView.builder(
                key: const ValueKey('ready_list'),
                padding: const EdgeInsets.symmetric(horizontal: Spacing.screen),
                buildDefaultDragHandles: false,
                header: header,
                // Room below the last step, so it is easy to drop a step
                // there; at large text the actions scroll with the list.
                // The voice switch (D58, amended 11 Dec) scrolls too, so
                // the pinned actions leave room for the steps on a small
                // phone.
                footer: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Spacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      VoiceCommandsSwitch(
                        subtitleStyle: text.bodySmall?.copyWith(
                          color: secondary,
                        ),
                      ),
                      if (scrollActions) ...[
                        const SizedBox(height: Spacing.m),
                        actions,
                      ],
                    ],
                  ),
                ),
                itemCount: steps.length,
                onReorderItem: _reorder,
                itemBuilder: (context, i) {
                  final step = steps[i];
                  final perSide = catalogue(step.exerciseId).dosage.perSide;
                  return Padding(
                    key: ValueKey('ready_key_${_keys[i]}'),
                    padding: const EdgeInsets.only(bottom: Spacing.s),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (changes.contains(i))
                          TurnLine(view: exercise(step.exerciseId).cameraView),
                        StepRow(
                          key: ValueKey('ready_step_$i'),
                          index: i,
                          name: catalogue(step.exerciseId).name,
                          dose: doseText(
                            step.dose,
                            perSide: perSide,
                            withRest: true,
                            followsExercise: i > 0,
                          ),
                          doseSpoken: doseSpokenText(
                            step.dose,
                            perSide: perSide,
                            withRest: true,
                            followsExercise: i > 0,
                          ),
                          exercise: exercise(step.exerciseId),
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
    );
  }
}
