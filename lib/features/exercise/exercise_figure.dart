import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/widgets/pose_figure.dart';
import 'demonstration.dart';

/// The still figure of an exercise (U1): one frame of its demonstration
/// clip, picked by `figureFrameIndex`, the far side grey, mirrored like the
/// front camera's preview (D14). For list tiles.
///
/// An empty [size] box while the clip loads, or if there is none: a figure
/// is never needed to use the app (M12).
class ExerciseFigure extends ConsumerWidget {
  const ExerciseFigure({super.key, required this.exercise, required this.size});

  final ExerciseDefinition exercise;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clip = ref.watch(demonstrationProvider(exercise.id)).value;
    if (clip == null) return SizedBox.square(dimension: size);
    return PoseFigure(
      clip: clip,
      frameIndex: figureFrameIndex(clip, exercise),
      farSide: figureFarSide(exercise),
      size: size,
    );
  }
}
