import '../coaching/target_guide.dart' show ImagePoint;
import 'demonstration_clip.dart';

/// Playing a [DemonstrationClip] as a loop, and framing it (M12).
///
/// A frame is shown from its own time until the next frame's: the player
/// never interpolates, so it draws only positions that were measured.
extension DemonstrationPlayback on DemonstrationClip {
  /// The average gap between frames. The last frame is held this long
  /// before the loop starts again, so it is on screen like any other frame.
  /// Zero for a one-frame clip.
  Duration get frameInterval => frames.length < 2
      ? Duration.zero
      : Duration(microseconds: duration.inMicroseconds ~/ (frames.length - 1));

  /// One pass of the loop: the clip's length plus the last frame's hold.
  Duration get loopLength => duration + frameInterval;

  /// Index of the frame on screen [elapsed] after the loop first started,
  /// wrapping round at [loopLength]. A negative [elapsed] counts as zero.
  int frameIndexAt(Duration elapsed) {
    final loop = loopLength.inMicroseconds;
    if (loop <= 0) return 0;
    final t = elapsed.isNegative ? 0 : elapsed.inMicroseconds % loop;
    // Last frame whose time is at or before t (frames are in time order).
    var lo = 0;
    var hi = frames.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (frames[mid].time.inMicroseconds <= t) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  /// The frame on screen halfway through the clip: the still shown when
  /// the system asks for reduced motion (M12, developer's choice 6 Dec).
  ///
  /// The clip pads the rep by the same time on each side
  /// ([demonstrationPadding]), so this is also about halfway through the
  /// rep. It is a time, not a measured turning point of the movement.
  int get middleFrameIndex => frameIndexAt(duration ~/ 2);

  /// This clip with its image area cut down to the box round every point of
  /// every frame, widened on each side by [marginShare] times the box's
  /// longer side (M12, developer's choice 6 Dec: crop to the figure).
  ///
  /// The box is fixed over the whole clip, so the figure moves inside it as
  /// it did in the recording. It may reach past the source image's edges
  /// when a landmark did (a landmark can be estimated off the picture).
  /// Points are shifted to the new box and the size rounded up to whole
  /// pixels. The source fields are kept, but the coordinates no longer
  /// match the source fixture's image. A clip with no points is returned
  /// unchanged.
  DemonstrationClip croppedToFigure({required double marginShare}) {
    if (!(marginShare >= 0)) {
      throw ArgumentError.value(marginShare, 'marginShare', 'must be >= 0');
    }
    double? minX, minY, maxX, maxY;
    for (final f in frames) {
      for (final p in f.points.values) {
        if (minX == null) {
          minX = maxX = p.x;
          minY = maxY = p.y;
        } else {
          if (p.x < minX) minX = p.x;
          if (p.x > maxX!) maxX = p.x;
          if (p.y < minY!) minY = p.y;
          if (p.y > maxY!) maxY = p.y;
        }
      }
    }
    if (minX == null) return this;
    final w = maxX! - minX;
    final h = maxY! - minY!;
    final margin = marginShare * (w > h ? w : h);
    final left = minX - margin;
    final top = minY - margin;
    // At least 1 px each way, so a figure with no width or height (one
    // point) still makes a valid clip.
    final width = (w + 2 * margin).ceil().clamp(1, 1 << 30);
    final height = (h + 2 * margin).ceil().clamp(1, 1 << 30);
    return DemonstrationClip(
      exercise: exercise,
      cameraView: cameraView,
      imageWidth: width,
      imageHeight: height,
      sourceFixture: sourceFixture,
      sourceRep: sourceRep,
      minLikelihood: minLikelihood,
      figureFrame: figureFrame,
      frames: [
        for (final f in frames)
          DemonstrationFrame(
            time: f.time,
            points: {
              for (final MapEntry(:key, :value) in f.points.entries)
                key: ImagePoint(value.x - left, value.y - top),
            },
          ),
      ],
    );
  }
}
