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

/// History with nothing to list yet (D62): [message] and a Browse
/// exercises button that opens the Exercises tab.
class HistoryEmptyState extends StatelessWidget {
  const HistoryEmptyState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => EmptyState(
    message: message,
    action: SecondaryButton(
      key: const ValueKey('history_browse_exercises'),
      label: 'Browse exercises',
      expand: false,
      onPressed: () => context.go(Routes.exercises),
    ),
  );
}
