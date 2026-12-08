import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/theme/app_theme.dart';
import '../../app/widgets/pose_figure.dart';

/// Plays an exercise's demonstration (D42, D43(i), M12) in the exercise
/// screen's tinted circle (D54, `ExerciseDetail.html`): the pose-figure
/// stick figure from one recorded rep, looping, mirrored like the front
/// camera's preview (D14). Never called perfect or verified form.
///
/// Play and pause belong to the screen's top bar: [choice] is the user's
/// Play (true) or Pause (false), or null before they tap. Then reduced
/// motion (`MediaQuery.disableAnimations`) decides: with it on, a still
/// frame halfway through the rep until the user taps Play (developer's
/// choice, 6 Dec). Pause holds the frame on screen; Play carries on from
/// it.
///
/// One box for the whole clip, so the figure does not jump in size or
/// place while it moves. Frames missing a joint the figure needs are not
/// drawn; the last drawable one stays.
class DemonstrationCircle extends StatefulWidget {
  const DemonstrationCircle({
    super.key,
    required this.clip,
    required this.exercise,
    required this.size,
    required this.choice,
  });

  /// The clip to play, already cropped to the figure.
  final DemonstrationClip clip;
  final ExerciseDefinition exercise;
  final double size;
  final bool? choice;

  /// Whether the demonstration moves, for [choice] in [context].
  static bool isPlaying(BuildContext context, bool? choice) =>
      choice ?? !MediaQuery.disableAnimationsOf(context);

  @override
  State<DemonstrationCircle> createState() => _DemonstrationCircleState();
}

class _DemonstrationCircleState extends State<DemonstrationCircle>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  final _shown = ValueNotifier<int?>(null);
  late Rect _bounds = _boundsOf(widget.clip);

  /// Where in the loop the ticker (re)started.
  Duration _from = Duration.zero;

  /// The ticker's elapsed time at its last tick.
  Duration _elapsed = Duration.zero;

  static const _mirror = true;

  static Rect _boundsOf(DemonstrationClip clip) =>
      PoseFigurePainter.unionBounds([
        for (final f in clip.frames)
          if (PoseFigure.canDraw(f)) f.points,
      ], mirror: _mirror);

  bool get _playing => DemonstrationCircle.isPlaying(context, widget.choice);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(DemonstrationCircle old) {
    super.didUpdateWidget(old);
    if (old.clip != widget.clip) {
      _bounds = _boundsOf(widget.clip);
      _ticker.stop();
      _from = Duration.zero;
      _elapsed = Duration.zero;
      _shown.value = null;
    }
    _sync();
  }

  /// Starts or stops the ticker to match [_playing], and picks the still.
  void _sync() {
    if (_playing) {
      if (!_ticker.isActive) {
        _elapsed = Duration.zero;
        _show(_from);
        _ticker.start();
      }
      return;
    }
    if (_ticker.isActive) {
      _from += _elapsed;
      _elapsed = Duration.zero;
      _ticker.stop();
    }
    if (widget.choice == null) {
      // Reduced motion and no tap yet: the halfway still, from which Play
      // continues.
      _from = widget.clip.frames[widget.clip.middleFrameIndex].time;
    }
    _show(_from);
  }

  void _onTick(Duration elapsed) {
    _elapsed = elapsed;
    _show(_from + elapsed);
  }

  void _show(Duration at) {
    final i = widget.clip.frameIndexAt(at);
    if (PoseFigure.canDraw(widget.clip.frames[i]) && _shown.value != i) {
      _shown.value = i;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final farSide = figureFarSide(widget.exercise);
    return Semantics(
      container: true,
      image: true,
      label:
          'Stick figure of one recorded rep of ${widget.exercise.name}'
          '${_playing ? ', playing' : ', paused'}',
      child: ExcludeSemantics(
        child: Container(
          key: const ValueKey('demonstration'),
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: colors.accentTint,
            shape: BoxShape.circle,
          ),
          padding: EdgeInsets.all(widget.size * 0.12),
          child: ValueListenableBuilder<int?>(
            valueListenable: _shown,
            builder: (context, index, _) => index == null
                ? const SizedBox.expand()
                : CustomPaint(
                    key: const ValueKey('demonstration_figure'),
                    size: Size.infinite,
                    painter: PoseFigurePainter(
                      points: widget.clip.frames[index].points,
                      farSide: farSide,
                      mirror: _mirror,
                      ink: colors.figure,
                      far: colors.figureFar,
                      rawBounds: _bounds,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
