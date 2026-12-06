import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import 'coaching_screen.dart';

/// Developer entry to the coaching flow, outside the home screen: pick an
/// exercise, the side facing the camera (including the untested right side)
/// and a rep target.
class CoachingDebugEntry extends StatefulWidget {
  const CoachingDebugEntry({super.key});

  @override
  State<CoachingDebugEntry> createState() => _CoachingDebugEntryState();
}

class _CoachingDebugEntryState extends State<CoachingDebugEntry> {
  Side _side = Side.left;
  int? _target;

  void _open(String exerciseId, {required bool sideView}) {
    Navigator.of(context).push(
      MaterialPageRoute<ExerciseSummary>(
        builder: (_) => CoachingScreen(
          exerciseId: exerciseId,
          nearSide: sideView ? _side : null,
          targetReps: _target,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Coaching (dev entry)')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Side facing the phone (side views)'),
        SegmentedButton<Side>(
          segments: const [
            ButtonSegment(value: Side.left, label: Text('Left')),
            ButtonSegment(value: Side.right, label: Text('Right')),
          ],
          selected: {_side},
          onSelectionChanged: (s) => setState(() => _side = s.single),
        ),
        const SizedBox(height: 16),
        const Text('Stop after'),
        SegmentedButton<int?>(
          segments: const [
            ButtonSegment(value: null, label: Text('Finish button')),
            ButtonSegment(value: 5, label: Text('5 reps')),
            ButtonSegment(value: 10, label: Text('10 reps')),
          ],
          selected: {_target},
          onSelectionChanged: (s) => setState(() => _target = s.single),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => _open('wall_slide', sideView: false),
          child: const Text('Wall slide'),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => _open('split_squat', sideView: true),
          child: const Text('Split squat'),
        ),
      ],
    ),
  );
}
