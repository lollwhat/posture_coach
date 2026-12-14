import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/theme/app_theme.dart';
import '../../app/widgets/movement_frame.dart';
import '../../app/widgets/pose_figure.dart';

/// Plays an exercise's demonstration (D42, D43(i), M12) in the exercise
/// screen's tinted circle (D54, `ExerciseDetail.html`): the pose-figure
/// silhouette from one recorded rep, looping, mirrored like the front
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
  late FigureMotion _motion = FigureMotion(widget.clip);
  late DemonstrationClip _loop = demonstrationLoop(widget.clip);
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
      _motion = FigureMotion(widget.clip);
      _loop = demonstrationLoop(widget.clip);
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
      _from = _loop.frames[_loop.middleFrameIndex].time;
    }
    _show(_from);
  }

  void _onTick(Duration elapsed) {
    _elapsed = elapsed;
    _show(_from + elapsed);
  }

  void _show(Duration at) {
    final i = _loop.frameIndexAt(at) + (_loop == widget.clip ? 0 : _first);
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
          'Silhouette of one recorded rep of ${widget.exercise.name}'
          '${_playing ? ', playing' : ', paused'}',
      child: ExcludeSemantics(
        child: MovementFrame(
          key: const ValueKey('demonstration'),
          size: widget.size,
          onTint: true,
          child: ValueListenableBuilder<int?>(
            valueListenable: _shown,
            builder: (context, index, _) => index == null
                ? const SizedBox.expand()
                : CustomPaint(
                    key: const ValueKey('demonstration_figure'),
                    size: Size.square(widget.size * .92),
                    painter: PoseFigurePainter(
                      points: widget.clip.frames[index].points,
                      motion: _motion,
                      index: index,
                      shirt: colors.accent,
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

// Only this recorded take has a second descent in the padding. Use source
// frames 11–43 inclusive, keeping the full clip for framing and contacts.
const _first = 10;
const _last = 42;

DemonstrationClip demonstrationLoop(DemonstrationClip clip) {
  final frames = clip.frames;
  if (clip.exercise != 'split_squat' ||
      clip.cameraView != CameraView.side ||
      clip.sourceFixture !=
          'split_squat_side_v2_front_developer_20261128T093940Z.json' ||
      clip.sourceRep != 1 ||
      frames.length != 52 ||
      frames[_first].time.inMicroseconds != 416061 ||
      frames[_last].time.inMicroseconds != 1749585 ||
      frames.last.time.inMicroseconds != 2122738 ||
      !frames.getRange(_first, _last + 1).every(PoseFigure.canDraw)) {
    return clip;
  }
  return DemonstrationClip(
    exercise: clip.exercise,
    cameraView: clip.cameraView,
    imageWidth: clip.imageWidth,
    imageHeight: clip.imageHeight,
    sourceFixture: clip.sourceFixture,
    sourceRep: clip.sourceRep,
    minLikelihood: clip.minLikelihood,
    frames: [
      for (final frame in frames.getRange(_first, _last + 1))
        DemonstrationFrame(
          time: frame.time - frames[_first].time,
          points: frame.points,
        ),
    ],
  );
}
