import 'dart:convert';

import '../pose/pose_frame.dart';
import 'dataset_source.dart';
import 'recording_script.dart';

/// A recorded landmark stream with its header and labels, in the fixture
/// format agreed as D11 (`docs/requirements.md` section 8.2).
///
/// - [frames] are raw landmarks as the platform adapter produced them,
///   before any smoothing, with capture timestamps relative to the start of
///   recording. A frame with no landmarks means the detector found no pose.
/// - Landmark data only, never image pixels (NF-4). Fixtures are only made
///   by the build-flag recording mode (D10).
final class PoseFixture {
  PoseFixture({
    required this.header,
    required this.labels,
    required List<PoseFrame> frames,
  }) : frames = List.unmodifiable(frames) {
    _validate();
  }

  /// The fixture format version this code reads and writes. Bump it, and
  /// migrate committed fixtures, whenever the JSON layout changes.
  static const int formatVersion = 1;

  /// Parses a fixture from [source], the text of a fixture file.
  ///
  /// Throws [FormatException] if the text is not valid JSON, has a missing
  /// or unsupported `formatVersion`, or is malformed.
  factory PoseFixture.decode(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException catch (e) {
      throw FormatException('PoseFixture: not valid JSON: ${e.message}');
    }
    return switch (json) {
      final Map<String, Object?> m => PoseFixture.fromJson(m),
      _ => throw const FormatException('PoseFixture: top level must be a map'),
    };
  }

  /// Throws [FormatException] if [json] has a missing or unsupported
  /// `formatVersion`, or is malformed.
  factory PoseFixture.fromJson(Map<String, Object?> json) {
    switch (json['formatVersion']) {
      case formatVersion:
        break;
      case final int v:
        throw FormatException(
          'PoseFixture: unsupported formatVersion $v; '
          'this code reads version $formatVersion',
        );
      case null:
        throw const FormatException('PoseFixture: missing "formatVersion"');
      default:
        throw const FormatException(
          'PoseFixture: "formatVersion" must be an int',
        );
    }
    Map<String, Object?> readMap(String key) => switch (json[key]) {
      final Map<String, Object?> m => m,
      _ => throw FormatException('PoseFixture: "$key" must be a map'),
    };
    final rawFrames = switch (json['frames']) {
      final List<Object?> l => l,
      _ => throw const FormatException('PoseFixture: "frames" must be a list'),
    };
    final frames = <PoseFrame>[];
    for (final (i, f) in rawFrames.indexed) {
      try {
        frames.add(switch (f) {
          final Map<String, Object?> m => PoseFrame.fromJson(m),
          _ => throw const FormatException('must be a map'),
        });
      } on FormatException catch (e) {
        throw FormatException('PoseFixture: frame $i: ${e.message}');
      }
    }
    return PoseFixture(
      header: FixtureHeader.fromJson(readMap('header')),
      labels: FixtureLabels.fromJson(readMap('labels')),
      frames: frames,
    );
  }

  final FixtureHeader header;
  final FixtureLabels labels;

  /// Frames in capture order. Unmodifiable.
  final List<PoseFrame> frames;

  /// Capture time of the last frame, i.e. the length of the recording.
  Duration get duration =>
      frames.isEmpty ? Duration.zero : frames.last.timestamp;

  /// Frames in which the detector found a pose.
  int get framesWithPose => frames.where((f) => f.landmarks.isNotEmpty).length;

  /// A copy keeping only frames and markers at or before [end], with the
  /// cut and [reason] appended to the header notes. Frames are unchanged.
  ///
  /// Only for removing movement after the script ended (e.g. walking to the
  /// phone), never frames from the middle of a take. Throws [ArgumentError]
  /// if [end] is negative, not before [duration], or before the end of a
  /// labelled rep.
  PoseFixture trimmedAt(Duration end, {required String reason}) {
    if (end < Duration.zero || end >= duration) {
      throw ArgumentError.value(
        end,
        'end',
        'must be >= 0 and before the fixture duration $duration',
      );
    }
    if (labels.reps.any((r) => r.end > end)) {
      throw ArgumentError.value(
        end,
        'end',
        'must not cut a labelled rep; trimming removes movement after the '
            'last rep only',
      );
    }
    String s(Duration d) => (d.inMilliseconds / 1000).toStringAsFixed(2);
    final note = 'Trimmed after ${s(end)} s (was ${s(duration)} s): $reason';
    final h = header;
    return PoseFixture(
      header: FixtureHeader(
        exercise: h.exercise,
        cameraView: h.cameraView,
        camera: h.camera,
        device: h.device,
        os: h.os,
        recordedAt: h.recordedAt,
        subject: h.subject,
        imageWidth: h.imageWidth,
        imageHeight: h.imageHeight,
        notes: [h.notes, note].where((n) => n.isNotEmpty).join(' '),
        dataset: h.dataset,
      ),
      labels: FixtureLabels(
        script: labels.script,
        markers: [...labels.markers.where((m) => m <= end)],
        reps: labels.reps,
      ),
      frames: [...frames.where((f) => f.timestamp <= end)],
    );
  }

  /// Readable JSON: header and labels indented, then one frame per line so
  /// the file stays diffable and easy to skim.
  String encode() {
    String nested(Object? value) => const JsonEncoder.withIndent(
      '  ',
    ).convert(value).replaceAll('\n', '\n  ');
    final b = StringBuffer()
      ..writeln('{')
      ..writeln('  "formatVersion": $formatVersion,')
      ..writeln('  "header": ${nested(header.toJson())},')
      ..writeln('  "labels": ${nested(labels.toJson())},')
      ..write('  "frames": [');
    for (final (i, f) in frames.indexed) {
      b
        ..write(i == 0 ? '\n' : ',\n')
        ..write('    ${jsonEncode(f.toJson())}');
    }
    b
      ..writeln(frames.isEmpty ? ']' : '\n  ]')
      ..writeln('}');
    return b.toString();
  }

  Map<String, Object?> toJson() => {
    'formatVersion': formatVersion,
    'header': header.toJson(),
    'labels': labels.toJson(),
    'frames': [for (final f in frames) f.toJson()],
  };

  void _validate() {
    if (labels.reps.isNotEmpty &&
        labels.reps.length != labels.script.expectedRepCount) {
      throw FormatException(
        'PoseFixture: ${labels.reps.length} labelled reps but the script has '
        '${labels.script.expectedRepCount}',
      );
    }
    if (labels.reps.isNotEmpty && labels.reps.last.end > duration) {
      throw FormatException(
        'PoseFixture: labelled rep ${labels.reps.last.repetition} ends at '
        '${labels.reps.last.end}, after the last frame at $duration',
      );
    }
    final script = labels.script;
    if (script.exercise != header.exercise) {
      throw FormatException(
        'PoseFixture: script exercise "${script.exercise}" does not match '
        'header exercise "${header.exercise}"',
      );
    }
    if (script.cameraView != header.cameraView) {
      throw FormatException(
        'PoseFixture: script camera view ${script.cameraView.name} does not '
        'match header camera view ${header.cameraView.name}',
      );
    }
    var previous = Duration.zero;
    for (final (i, f) in frames.indexed) {
      // Strictly increasing so time-based smoothing never sees dt == 0.
      if (i == 0 ? f.timestamp < previous : f.timestamp <= previous) {
        throw FormatException(
          'PoseFixture: frame $i timestamp ${f.timestamp} is not after '
          '$previous; timestamps must be >= 0 and strictly increasing',
        );
      }
      previous = f.timestamp;
      if (f.imageWidth != header.imageWidth ||
          f.imageHeight != header.imageHeight) {
        throw FormatException(
          'PoseFixture: frame $i image ${f.imageWidth}x${f.imageHeight} does '
          'not match header ${header.imageWidth}x${header.imageHeight}',
        );
      }
    }
  }
}

/// Which physical camera recorded the fixture.
enum FixtureCamera {
  front,
  rear,

  /// A fixed camera that is not a phone's, e.g. a public dataset's room
  /// camera (D50). Only with a [DatasetSource] in the header.
  external;

  /// Throws [FormatException] for an unknown name.
  static FixtureCamera fromName(String name) =>
      values.asNameMap()[name] ??
      (throw FormatException('Unknown camera "$name"'));
}

/// Recording conditions (D11 header).
final class FixtureHeader {
  FixtureHeader({
    required this.exercise,
    required this.cameraView,
    required this.camera,
    required this.device,
    required this.os,
    required DateTime recordedAt,
    required this.subject,
    required this.imageWidth,
    required this.imageHeight,
    this.notes = '',
    this.dataset,
  }) : recordedAt = recordedAt.toUtc() {
    if (!subjectPattern.hasMatch(subject)) {
      throw FormatException(
        'FixtureHeader: "subject" must be "developer", an anonymous '
        'participant code like P01, or a dataset person id like '
        'rehab24-6:3, never a name',
        subject,
      );
    }
    final fromDataset = datasetSubjectPattern.hasMatch(subject);
    if (fromDataset != (dataset != null) ||
        (camera == FixtureCamera.external) != (dataset != null)) {
      throw FormatException(
        'FixtureHeader: a dataset subject, the "external" camera and the '
        '"dataset" block go together (subject "$subject", camera '
        '${camera.name}, dataset ${dataset == null ? 'absent' : 'present'})',
      );
    }
    if (imageWidth <= 0 || imageHeight <= 0) {
      throw FormatException(
        'FixtureHeader: image size must be positive, was '
        '${imageWidth}x$imageHeight',
      );
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory FixtureHeader.fromJson(Map<String, Object?> json) {
    String readString(String key) => switch (json[key]) {
      final String v => v,
      _ => throw FormatException('FixtureHeader: "$key" must be a string'),
    };
    int readInt(String key) => switch (json[key]) {
      final int v => v,
      _ => throw FormatException('FixtureHeader: "$key" must be an int'),
    };
    final recordedAt = DateTime.tryParse(readString('recordedAt'));
    if (recordedAt == null || !recordedAt.isUtc) {
      throw const FormatException(
        'FixtureHeader: "recordedAt" must be an ISO 8601 UTC time',
      );
    }
    return FixtureHeader(
      exercise: readString('exercise'),
      cameraView: CameraView.fromName(readString('cameraView')),
      camera: FixtureCamera.fromName(readString('camera')),
      device: readString('device'),
      os: readString('os'),
      recordedAt: recordedAt,
      subject: readString('subject'),
      imageWidth: readInt('imageWidth'),
      imageHeight: readInt('imageHeight'),
      notes: json.containsKey('notes') ? readString('notes') : '',
      dataset: switch (json['dataset']) {
        null => null,
        final Map<String, Object?> m => DatasetSource.fromJson(m),
        _ => throw const FormatException(
          'FixtureHeader: "dataset" must be a map',
        ),
      },
    );
  }

  /// `developer`, an anonymous participant code (letters then digits,
  /// e.g. `P01`), or a public dataset's person id ([datasetSubjectPattern]).
  /// Names are rejected.
  static final subjectPattern = RegExp(
    r'^(developer|[A-Z]{1,3}[0-9]{1,4}|rehab24-6:[0-9]{1,4})$',
  );

  /// A public dataset's anonymous person id, e.g. `rehab24-6:3` (D50).
  static final datasetSubjectPattern = RegExp(r'^rehab24-6:[0-9]{1,4}$');

  /// Exercise identifier, e.g. `wall_slide`.
  final String exercise;
  final CameraView cameraView;
  final FixtureCamera camera;

  /// Hardware model identifier, e.g. `iPhone17,4`.
  final String device;

  /// Operating system and version.
  final String os;

  /// When recording started, in UTC.
  final DateTime recordedAt;

  /// `developer` or an anonymous participant code.
  final String subject;

  /// Upright image size the landmarks are expressed in.
  final int imageWidth;
  final int imageHeight;

  /// Free text: lighting, distance, anything that departed from the script.
  final String notes;

  /// Source, licence and evaluation set of a fixture converted from a
  /// public dataset (D50); `null` for the developer's own recordings.
  final DatasetSource? dataset;

  Map<String, Object?> toJson() => {
    'exercise': exercise,
    'cameraView': cameraView.name,
    'camera': camera.name,
    'device': device,
    'os': os,
    'recordedAt': recordedAt.toIso8601String(),
    'subject': subject,
    'imageWidth': imageWidth,
    'imageHeight': imageHeight,
    'notes': notes,
    if (dataset case final d?) 'dataset': d.toJson(),
  };
}

/// What happened in the recording, as known at recording time (D11 labels).
final class FixtureLabels {
  FixtureLabels({
    required this.script,
    required List<Duration> markers,
    List<LabelledRep> reps = const [],
  }) : markers = List.unmodifiable(markers),
       reps = List.unmodifiable(reps) {
    LabelledRep? before;
    for (final r in this.reps) {
      if (before != null &&
          (r.repetition <= before.repetition || r.start <= before.end)) {
        throw FormatException(
          'FixtureLabels: labelled reps must be in order and not overlap '
          '(rep ${r.repetition} after rep ${before.repetition})',
        );
      }
      before = r;
    }
    var previous = Duration.zero;
    for (final m in this.markers) {
      if (m < previous) {
        throw const FormatException(
          'FixtureLabels: markers must be >= 0 and non-decreasing',
        );
      }
      previous = m;
    }
  }

  /// Throws [FormatException] if [json] is malformed.
  factory FixtureLabels.fromJson(Map<String, Object?> json) => FixtureLabels(
    script: switch (json['script']) {
      final Map<String, Object?> m => RecordingScript.fromJson(m),
      _ => throw const FormatException('FixtureLabels: "script" must be a map'),
    },
    markers: switch (json['markerTimestampsUs']) {
      final List<Object?> l => [
        for (final v in l)
          switch (v) {
            final int us => Duration(microseconds: us),
            _ => throw const FormatException(
              'FixtureLabels: "markerTimestampsUs" must hold ints',
            ),
          },
      ],
      _ => throw const FormatException(
        'FixtureLabels: "markerTimestampsUs" must be a list',
      ),
    },
    reps: switch (json['reps']) {
      null => const [],
      final List<Object?> l => [
        for (final r in l)
          switch (r) {
            final Map<String, Object?> m => LabelledRep.fromJson(m),
            _ => throw const FormatException(
              'FixtureLabels: each labelled rep must be a map',
            ),
          },
      ],
      _ => throw const FormatException('FixtureLabels: "reps" must be a list'),
    },
  );

  /// The script the person followed. Its [RecordingScript.expectedRepCount]
  /// and [RecordingScript.repFaults] are the expected outcome.
  final RecordingScript script;

  /// Times, on the frame clock, at which the recorder tapped the marker
  /// (one tap per rep, as close to the end of each rep as they could).
  /// Human reaction time is in these, so they locate reps roughly, not
  /// exactly. May be empty if nobody could tap.
  final List<Duration> markers;

  /// Reps labelled by a source dataset, with their times and labels, in
  /// order (D50). Empty for the developer's own recordings, whose labels are
  /// the [script].
  final List<LabelledRep> reps;

  Map<String, Object?> toJson() => {
    'script': script.toJson(),
    'markerTimestampsUs': [for (final m in markers) m.inMicroseconds],
    if (reps.isNotEmpty) 'reps': [for (final r in reps) r.toJson()],
  };
}
