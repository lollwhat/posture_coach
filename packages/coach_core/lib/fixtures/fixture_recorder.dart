import '../pose/pose_frame.dart';

/// Collects raw frames and rep markers for one fixture recording.
///
/// Timestamps passed in are on the live pipeline's clock; the recorder
/// rebases them so the recording starts at zero. Frames are stored exactly
/// as given (no smoothing). Frames captured before [startedAt] (in flight
/// when recording began) or after [stop] are left out.
final class FixtureRecorder {
  FixtureRecorder({required this.startedAt});

  /// Pipeline time at which recording started.
  final Duration startedAt;

  final List<PoseFrame> _frames = [];
  final List<Duration> _markers = [];
  Duration? _stoppedAt;

  /// Upright image size of the recorded frames, or `null` before the first.
  int? get imageWidth => _imageWidth;
  int? get imageHeight => _imageHeight;
  int? _imageWidth;
  int? _imageHeight;

  bool get stopped => _stoppedAt != null;

  /// Frames recorded so far, rebased to start at zero. Copies the list.
  List<PoseFrame> get frames => List.unmodifiable(_frames);

  /// Number of frames recorded so far, without copying.
  int get frameCount => _frames.length;

  /// Marker times so far, rebased to start at zero.
  List<Duration> get markers => List.unmodifiable(_markers);

  /// Frames recorded so far in which a pose was found.
  int get framesWithPose => _framesWithPose;
  int _framesWithPose = 0;

  /// Adds a processed frame captured at [capturedAt]. [frame] is `null` when
  /// the detector found no pose; it is stored as a frame with no landmarks.
  ///
  /// Throws [StateError] if the image size changes during a recording.
  void addFrame({
    required Duration capturedAt,
    required PoseFrame? frame,
    required int imageWidth,
    required int imageHeight,
  }) {
    if (capturedAt < startedAt) return;
    if (_stoppedAt case final stop? when capturedAt > stop) return;
    if ((_imageWidth ?? imageWidth) != imageWidth ||
        (_imageHeight ?? imageHeight) != imageHeight) {
      throw StateError(
        'Image size changed during recording: '
        '${_imageWidth}x$_imageHeight -> ${imageWidth}x$imageHeight',
      );
    }
    _imageWidth = imageWidth;
    _imageHeight = imageHeight;
    // Keep timestamps strictly increasing (PoseFixture requires it).
    if (_frames.isNotEmpty &&
        capturedAt - startedAt <= _frames.last.timestamp) {
      return;
    }
    if (frame != null) _framesWithPose++;
    _frames.add(
      PoseFrame(
        timestamp: capturedAt - startedAt,
        imageWidth: imageWidth,
        imageHeight: imageHeight,
        landmarks: frame?.landmarks ?? const {},
      ),
    );
  }

  /// Records a rep marker tapped at [at]. Ignored after [stop].
  void mark(Duration at) {
    if (stopped || at < startedAt) return;
    _markers.add(at - startedAt);
  }

  /// Stops recording at [at]; later frames and markers are ignored.
  void stop(Duration at) => _stoppedAt ??= at;
}
