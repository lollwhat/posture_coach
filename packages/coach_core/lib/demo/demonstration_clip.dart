import 'dart:convert';

import '../coaching/target_guide.dart' show ImagePoint;
import '../fixtures/recording_script.dart';
import '../pose/joint.dart';
import '../pose/landmark.dart';
import '../pose/pose_frame.dart';

/// A short stick-figure demonstration of one exercise (D42, D43(i); M5),
/// cut from one rep of the developer's own recorded take by
/// `tool/make_demo.dart`. The app calls it a "demonstration", never perfect
/// or verified form.
///
/// Format (version [formatVersion]):
///
/// - `exercise`, `cameraView`, `imageWidth`, `imageHeight`: as in the source
///   fixture header. Points are in that upright image's pixel coordinates,
///   keyed by the user's anatomical side (already un-mirrored, like every
///   [PoseFrame]); the player applies the display mirroring.
/// - `source`: the fixture file name and the 1-based rep number (as the
///   shipped exercise definition counts reps on that take).
/// - `minLikelihood`: a landmark is kept in a frame only if its likelihood
///   is at least this value, the threshold the skeleton painter uses to draw
///   a landmark at full strength ([PoseFrame.defaultMinLikelihood], 0.5).
///   Weaker landmarks are left out, not stored faint.
/// - `frames`: each has `timeUs`, microseconds from the first frame (the
///   first is 0, then strictly increasing), and `points`, x and y per
///   landmark as `[x, y]`, rounded to 0.1 px. No z and no likelihood.
/// - `figureFrame` (optional): the 0-based index of the frame drawn as the
///   exercise's still pose figure (U1, D54). When absent, the figure uses
///   the default frame ([figureFrameIndex]). Older files without it stay
///   valid version 1 files.
///
/// Landmark positions only, never image pixels (NF-4).
final class DemonstrationClip {
  DemonstrationClip({
    required this.exercise,
    required this.cameraView,
    required this.imageWidth,
    required this.imageHeight,
    required this.sourceFixture,
    required this.sourceRep,
    required this.minLikelihood,
    required List<DemonstrationFrame> frames,
    this.figureFrame,
  }) : frames = List.unmodifiable(frames) {
    _validate();
  }

  /// The clip format version this code reads and writes.
  static const int formatVersion = 1;

  /// Parses a clip from [source], the text of a clip file.
  ///
  /// Throws [FormatException] if the text is not valid JSON, has a missing
  /// or unsupported `formatVersion`, or is malformed.
  factory DemonstrationClip.decode(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (e) {
      throw FormatException('DemonstrationClip: not valid JSON: ${e.message}');
    }
    return switch (json) {
      final Map<String, Object?> m => DemonstrationClip.fromJson(m),
      _ => throw const FormatException(
        'DemonstrationClip: top level must be a map',
      ),
    };
  }

  /// Throws [FormatException] if [json] is malformed.
  factory DemonstrationClip.fromJson(Map<String, Object?> json) {
    switch (json['formatVersion']) {
      case formatVersion:
        break;
      case final int v:
        throw FormatException(
          'DemonstrationClip: unsupported formatVersion $v; '
          'this code reads version $formatVersion',
        );
      default:
        throw const FormatException(
          'DemonstrationClip: "formatVersion" must be an int',
        );
    }
    String readString(Map<String, Object?> m, String key) => switch (m[key]) {
      final String v => v,
      _ => throw FormatException('DemonstrationClip: "$key" must be a string'),
    };
    int readInt(Map<String, Object?> m, String key) => switch (m[key]) {
      final int v => v,
      _ => throw FormatException('DemonstrationClip: "$key" must be an int'),
    };
    final source = switch (json['source']) {
      final Map<String, Object?> m => m,
      _ => throw const FormatException(
        'DemonstrationClip: "source" must be a map',
      ),
    };
    final rawFrames = switch (json['frames']) {
      final List<Object?> l => l,
      _ => throw const FormatException(
        'DemonstrationClip: "frames" must be a list',
      ),
    };
    final frames = <DemonstrationFrame>[];
    for (final (i, f) in rawFrames.indexed) {
      try {
        frames.add(switch (f) {
          final Map<String, Object?> m => DemonstrationFrame.fromJson(m),
          _ => throw const FormatException('must be a map'),
        });
      } on FormatException catch (e) {
        throw FormatException('DemonstrationClip: frame $i: ${e.message}');
      }
    }
    return DemonstrationClip(
      exercise: readString(json, 'exercise'),
      cameraView: CameraView.fromName(readString(json, 'cameraView')),
      imageWidth: readInt(json, 'imageWidth'),
      imageHeight: readInt(json, 'imageHeight'),
      sourceFixture: readString(source, 'fixture'),
      sourceRep: readInt(source, 'rep'),
      minLikelihood: switch (json['minLikelihood']) {
        final num v => v.toDouble(),
        _ => throw const FormatException(
          'DemonstrationClip: "minLikelihood" must be a number',
        ),
      },
      frames: frames,
      figureFrame: switch (json['figureFrame']) {
        null => null,
        final int v => v,
        _ => throw const FormatException(
          'DemonstrationClip: "figureFrame" must be an int',
        ),
      },
    );
  }

  /// Exercise identifier, e.g. `wall_slide`.
  final String exercise;
  final CameraView cameraView;

  /// Upright image size the points are expressed in.
  final int imageWidth;
  final int imageHeight;

  /// File name of the fixture the rep was cut from.
  final String sourceFixture;

  /// 1-based rep number within [sourceFixture].
  final int sourceRep;

  /// Landmarks below this likelihood were left out of every frame.
  final double minLikelihood;

  /// Frames in time order. Unmodifiable; never empty.
  final List<DemonstrationFrame> frames;

  /// Index into [frames] of the still pose figure, or `null` for the
  /// default frame (see `figureFrameIndex`).
  final int? figureFrame;

  /// Time of the last frame, i.e. the length of one loop.
  Duration get duration => frames.last.time;

  /// Readable JSON with one frame per line, as fixtures are written.
  String encode() {
    final b = StringBuffer()
      ..writeln('{')
      ..writeln('  "formatVersion": $formatVersion,')
      ..writeln('  "exercise": ${jsonEncode(exercise)},')
      ..writeln('  "cameraView": ${jsonEncode(cameraView.name)},')
      ..writeln('  "imageWidth": $imageWidth,')
      ..writeln('  "imageHeight": $imageHeight,')
      ..writeln(
        '  "source": ${jsonEncode({'fixture': sourceFixture, 'rep': sourceRep})},',
      )
      ..writeln('  "minLikelihood": ${jsonEncode(minLikelihood)},');
    if (figureFrame case final f?) b.writeln('  "figureFrame": $f,');
    b.write('  "frames": [');
    for (final (i, f) in frames.indexed) {
      b
        ..write(i == 0 ? '\n' : ',\n')
        ..write('    ${jsonEncode(f.toJson())}');
    }
    b
      ..writeln('\n  ]')
      ..writeln('}');
    return b.toString();
  }

  Map<String, Object?> toJson() => {
    'formatVersion': formatVersion,
    'exercise': exercise,
    'cameraView': cameraView.name,
    'imageWidth': imageWidth,
    'imageHeight': imageHeight,
    'source': {'fixture': sourceFixture, 'rep': sourceRep},
    'minLikelihood': minLikelihood,
    'figureFrame': ?figureFrame,
    'frames': [for (final f in frames) f.toJson()],
  };

  void _validate() {
    if (exercise.isEmpty) {
      throw const FormatException('DemonstrationClip: "exercise" is empty');
    }
    if (imageWidth <= 0 || imageHeight <= 0) {
      throw FormatException(
        'DemonstrationClip: image size must be positive, was '
        '${imageWidth}x$imageHeight',
      );
    }
    if (sourceRep < 1) {
      throw FormatException(
        'DemonstrationClip: source rep must be 1 or more, was $sourceRep',
      );
    }
    if (!(minLikelihood >= 0 && minLikelihood <= 1)) {
      throw FormatException(
        'DemonstrationClip: minLikelihood must be in [0, 1], was '
        '$minLikelihood',
      );
    }
    if (frames.isEmpty) {
      throw const FormatException('DemonstrationClip: no frames');
    }
    if (figureFrame case final f? when f < 0 || f >= frames.length) {
      throw FormatException(
        'DemonstrationClip: figureFrame must be a frame index from 0 to '
        '${frames.length - 1}, was $f',
      );
    }
    if (frames.first.time != Duration.zero) {
      throw FormatException(
        'DemonstrationClip: first frame must be at 0, was '
        '${frames.first.time}',
      );
    }
    for (var i = 1; i < frames.length; i++) {
      if (frames[i].time <= frames[i - 1].time) {
        throw FormatException(
          'DemonstrationClip: frame $i time ${frames[i].time} is not after '
          '${frames[i - 1].time}',
        );
      }
    }
  }
}

/// One frame of a [DemonstrationClip].
final class DemonstrationFrame {
  DemonstrationFrame({
    required this.time,
    required Map<Joint, ImagePoint> points,
  }) : points = Map.unmodifiable(points) {
    for (final MapEntry(:key, :value) in this.points.entries) {
      if (!value.x.isFinite || !value.y.isFinite) {
        throw FormatException(
          'DemonstrationFrame: ${key.name} must have finite x and y',
        );
      }
    }
  }

  /// Throws [FormatException] if [json] is malformed or names an unknown
  /// joint.
  factory DemonstrationFrame.fromJson(Map<String, Object?> json) {
    final time = switch (json['timeUs']) {
      final int us => Duration(microseconds: us),
      _ => throw const FormatException('"timeUs" must be an int'),
    };
    final rawPoints = switch (json['points']) {
      final Map<String, Object?> m => m,
      _ => throw const FormatException('"points" must be a map'),
    };
    return DemonstrationFrame(
      time: time,
      points: {
        for (final MapEntry(:key, :value) in rawPoints.entries)
          _jointByName(key): switch (value) {
            [final num x, final num y] => ImagePoint(
              x.toDouble(),
              y.toDouble(),
            ),
            _ => throw FormatException('point "$key" must be [x, y]'),
          },
      },
    );
  }

  /// Time from the clip's first frame.
  final Duration time;

  /// Kept landmarks in image pixels. Unmodifiable.
  final Map<Joint, ImagePoint> points;

  /// This frame as a [PoseFrame], so the app can draw it with the same
  /// skeleton painter as live coaching. Every point gets likelihood 1 (only
  /// strong landmarks were kept) and z 0.
  PoseFrame toPoseFrame({required int imageWidth, required int imageHeight}) =>
      PoseFrame(
        timestamp: time,
        imageWidth: imageWidth,
        imageHeight: imageHeight,
        landmarks: {
          for (final MapEntry(:key, :value) in points.entries)
            key: Landmark(x: value.x, y: value.y, likelihood: 1),
        },
      );

  Map<String, Object?> toJson() => {
    'timeUs': time.inMicroseconds,
    'points': {
      for (final MapEntry(:key, :value) in points.entries)
        key.name: [value.x, value.y],
    },
  };
}

final _jointsByName = Joint.values.asNameMap();

Joint _jointByName(String name) =>
    _jointsByName[name] ?? (throw FormatException('Unknown joint "$name"'));
