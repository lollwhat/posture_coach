import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../coaching/pose_spike/skeleton_painter.dart';

/// The tallest the figure is drawn, in logical points. A display choice:
/// the cropped clips are tall and narrow, and at full width they would push
/// the rest of the exercise screen far down.
const demonstrationMaxFigureHeight = 300.0;

/// Plays an exercise's demonstration (D42, D43(i); M12): a looping stick
/// figure from one of the developer's recorded reps, drawn with the
/// coaching skeleton's painter and colours, in a dark frame titled
/// "Demonstration". Never called perfect or verified form.
///
/// With reduced motion on (`MediaQuery.disableAnimations`), it shows a still
/// frame halfway through the rep and does not move until the user taps
/// Play (developer's choice, 6 Dec). Pause holds the frame on screen.
///
/// The visual design spec calls this component `DemonstrationFrame`; that
/// name is already `coach_core`'s clip frame, hence `DemonstrationPlayer`.
class DemonstrationPlayer extends StatefulWidget {
  const DemonstrationPlayer({
    super.key,
    required this.clip,
    required this.exerciseName,
    required this.mirrorDisplay,
  });

  /// The clip to play, already cropped to the figure.
  final DemonstrationClip clip;

  /// For the screen-reader description, e.g. "Wall slide".
  final String exerciseName;

  /// Flip left and right as the front camera's live preview does, so the
  /// figure moves the way the user will see themselves move.
  final bool mirrorDisplay;

  @override
  State<DemonstrationPlayer> createState() => _DemonstrationPlayerState();
}

class _DemonstrationPlayerState extends State<DemonstrationPlayer>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  late List<PoseFrame> _frames = _poseFrames(widget.clip);
  late final ValueNotifier<PoseFrame?> _shown = ValueNotifier(null);

  /// Where in the loop the ticker (re)started.
  Duration _from = Duration.zero;

  /// The ticker's elapsed time at its last tick.
  Duration _elapsed = Duration.zero;

  /// The user's Play (true) or Pause (false); `null` until they tap, and
  /// then reduced motion decides.
  bool? _choice;

  bool _reduceMotion = false;

  bool get _playing => _choice ?? !_reduceMotion;

  static List<PoseFrame> _poseFrames(DemonstrationClip clip) => [
    for (final f in clip.frames)
      f.toPoseFrame(imageWidth: clip.imageWidth, imageHeight: clip.imageHeight),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(DemonstrationPlayer old) {
    super.didUpdateWidget(old);
    if (old.clip != widget.clip) {
      _frames = _poseFrames(widget.clip);
      _ticker.stop();
      _from = Duration.zero;
      _elapsed = Duration.zero;
      _shown.value = null;
      _sync();
    }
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
    if (_choice == null) {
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
    final frame = _frames[widget.clip.frameIndexAt(at)];
    if (!identical(_shown.value, frame)) _shown.value = frame;
  }

  void _toggle() {
    setState(() => _choice = !_playing);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = CoachColors.of(context);
    final clip = widget.clip;
    final aspect = clip.imageWidth / clip.imageHeight;
    final playing = _playing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          key: const ValueKey('demonstration'),
          decoration: BoxDecoration(
            color: colors.camera,
            borderRadius: BorderRadius.circular(Radii.large),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.l,
              Spacing.xs,
              Spacing.xs,
              Spacing.l,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        container: true,
                        header: true,
                        child: Text(
                          'Demonstration',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colors.onCamera,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('demonstration_play_pause'),
                      onPressed: _toggle,
                      tooltip: playing
                          ? 'Pause demonstration'
                          : 'Play demonstration',
                      color: colors.onCamera,
                      icon: Icon(
                        playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                    ),
                  ],
                ),
                LayoutBuilder(
                  builder: (context, box) {
                    final height = (box.maxWidth / aspect).clamp(
                      0.0,
                      demonstrationMaxFigureHeight,
                    );
                    return Semantics(
                      container: true,
                      image: true,
                      label:
                          'Stick figure of one rep of ${widget.exerciseName}'
                          '${playing ? ', playing' : ', paused'}',
                      child: SizedBox(
                        height: height,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: aspect,
                            child: CustomPaint(
                              key: const ValueKey('demonstration_figure'),
                              painter: SkeletonPainter(
                                _shown,
                                mirrorDisplay: widget.mirrorDisplay,
                                palette: colors.skeleton,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Spacing.s),
        Semantics(
          container: true,
          child: Text(
            'A stick figure from one recorded rep.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
