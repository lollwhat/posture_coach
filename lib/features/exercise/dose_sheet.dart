import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../../app/theme/tokens.dart';
import '../../app/widgets/app_sheet.dart';
import '../../app/widgets/value_stepper.dart';
import 'dose_text.dart';

/// What the dose sheet gives back: the dose chosen with Done, or a request
/// to remove the step (only offered when [showDoseSheet] has a
/// `removeLabel`).
sealed class DoseSheetResult {
  const DoseSheetResult();
}

final class DoseChosen extends DoseSheetResult {
  const DoseChosen(this.dose);

  final Dose dose;
}

final class DoseRemoved extends DoseSheetResult {
  const DoseRemoved();
}

/// Opens the dose sheet (D52, `DoseSheet.html`) for [exerciseName],
/// starting at [initial]. Done gives [DoseChosen]; Reset goes back to
/// [defaultDose] (the catalogue default, `Dose.defaultFor`) without
/// closing. With [removeLabel] (the routine builder's "Remove from
/// routine", R4) a quiet button under the steppers gives [DoseRemoved].
/// Closing the sheet any other way gives null: nothing changes.
Future<DoseSheetResult?> showDoseSheet({
  required BuildContext context,
  required String exerciseName,
  required Dose initial,
  required Dose defaultDose,
  String? subtitle,
  bool followsExercise = false,
  String? removeLabel,
}) => showAppSheet<DoseSheetResult>(
  context: context,
  builder: (_) => DoseSheet(
    exerciseName: exerciseName,
    initial: initial,
    defaultDose: defaultDose,
    subtitle: subtitle,
    followsExercise: followsExercise,
    removeLabel: removeLabel,
  ),
);

/// The dose sheet's content. Sets, reps per set or hold time, and rest
/// between sets, each a [ValueStepper] held inside [DoseLimits] (D52): the
/// limits are input limits against mistakes, not advice. Form cues and
/// camera results never change a dose (D52, NF-6).
class DoseSheet extends StatefulWidget {
  const DoseSheet({
    super.key,
    required this.exerciseName,
    required this.initial,
    required this.defaultDose,
    this.subtitle,
    this.followsExercise = false,
    this.removeLabel,
  });

  final String exerciseName;
  final Dose initial;
  final Dose defaultDose;
  final String? subtitle;
  final bool followsExercise;
  final String? removeLabel;

  @override
  State<DoseSheet> createState() => _DoseSheetState();
}

class _DoseSheetState extends State<DoseSheet> {
  late Dose _dose = widget.initial;

  void _set(Dose Function(Dose d) change) =>
      setState(() => _dose = change(_dose));

  @override
  Widget build(BuildContext context) {
    final dose = _dose;
    final timing = restTiming(dose, followsExercise: widget.followsExercise);
    return AppSheet(
      key: const ValueKey('dose_sheet'),
      title: '${widget.exerciseName} dose',
      subtitle: widget.subtitle ?? 'Set it to what your plan says',
      actionLabel: 'Reset',
      onAction: () => setState(() => _dose = widget.defaultDose),
      primaryLabel: 'Done',
      onPrimary: () => Navigator.of(context).pop(DoseChosen(_dose)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DividedRows(
            children: [
              ValueStepper(
                key: const ValueKey('dose_sets'),
                label: 'Sets',
                value: dose.sets,
                min: DoseLimits.minSets,
                max: DoseLimits.maxSets,
                decreaseLabel: 'Fewer sets',
                increaseLabel: 'More sets',
                onChanged: (v) => _set((d) => d.copyWith(sets: v)),
              ),
              if (dose.holdSeconds case final hold?)
                ValueStepper(
                  key: const ValueKey('dose_hold'),
                  label: 'Hold',
                  value: hold,
                  min: DoseLimits.minHoldSeconds,
                  max: DoseLimits.maxHoldSeconds,
                  format: (s) => '$s s',
                  decreaseLabel: 'Shorter hold',
                  increaseLabel: 'Longer hold',
                  onChanged: (v) => _set((d) => d.copyWith(holdSeconds: v)),
                )
              else
                ValueStepper(
                  key: const ValueKey('dose_reps'),
                  label: 'Reps per set',
                  value: dose.reps!,
                  min: DoseLimits.minReps,
                  max: DoseLimits.maxReps,
                  decreaseLabel: 'Fewer reps',
                  increaseLabel: 'More reps',
                  onChanged: (v) => _set((d) => d.copyWith(reps: v)),
                ),
              ValueStepper(
                key: const ValueKey('dose_rest'),
                label: timing == null ? 'Rest if you add sets' : 'Rest $timing',
                value: dose.restSeconds,
                min: DoseLimits.minRestSeconds,
                max: DoseLimits.maxRestSeconds,
                step: DoseLimits.restStepSeconds,
                format: (s) => '$s s',
                decreaseLabel: 'Shorter rest',
                increaseLabel: 'Longer rest',
                onChanged: (v) => _set((d) => d.copyWith(restSeconds: v)),
              ),
            ],
          ),
          if (widget.removeLabel case final remove?) ...[
            const SizedBox(height: Spacing.s),
            TextButton(
              key: const ValueKey('dose_remove'),
              onPressed: () => Navigator.of(context).pop(const DoseRemoved()),
              child: Text(remove),
            ),
          ],
        ],
      ),
    );
  }
}
