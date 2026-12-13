import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/states.dart';

/// What History's Routines view says before its first run with a saved set
/// (D62).
const routinesEmptyText = 'Routines you run show here after your first set.';

/// What History's Exercises view says before its first saved set (D62).
const exercisesEmptyText = 'Your sessions show here after your first set.';

/// An empty History view with an action to see saved sessions or exercises.
class HistoryEmptyState extends StatelessWidget {
  const HistoryEmptyState({
    super.key,
    required this.message,
    this.onViewExerciseHistory,
  });

  final String message;
  final VoidCallback? onViewExerciseHistory;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * .06),
    child: EmptyState(
      message: message,
      action: SecondaryButton(
        key: ValueKey(
          onViewExerciseHistory == null
              ? 'history_browse_exercises'
              : 'history_view_exercise_history',
        ),
        label: onViewExerciseHistory == null
            ? 'Browse exercises'
            : 'View exercise history',
        icon: onViewExerciseHistory == null
            ? Icons.directions_run_rounded
            : Icons.history_rounded,
        expand: false,
        onPressed: onViewExerciseHistory ?? () => context.go(Routes.exercises),
      ),
    ),
  );
}
