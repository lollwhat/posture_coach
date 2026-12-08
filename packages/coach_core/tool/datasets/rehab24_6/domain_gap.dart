// Domain-gap check between REHAB24-6 and the app's setting (sprint module
// D6, D50). Run locally against the data folder, never in CI: the dataset
// fixtures stay outside the repository (D50(f)).
//
// How each figure is measured is pre-registered in
// docs/evaluation/rehab24-6-plan.md (section 5, and the 8 Dec amendment on
// the D6 gate in section 8). Tuning subjects only: held-out subjects' files
// are skipped before any frame is measured, and the developer's takes are
// limited to the 28 Nov tuning takes.
//
// Usage (from packages/coach_core), after tool/datasets/rehab24_6/near_side.py:
//   dart run tool/datasets/rehab24_6/domain_gap.dart \
//       ~/Desktop/fyp-external-data/rehab24-6/fixtures test/fixtures/recorded
//
// Prints Markdown tables for docs/evaluation/rehab24-6-domain-gap.md.
import 'dart:convert';
import 'dart:io';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';

/// The developer's takes module D6 step 2 compares with (28 Nov 2026).
final _developerDay = DateTime.utc(2026, 11, 28);

/// Gate limits (pre-registration section 5, developer's numbers).
const _maxMedianAngleDiff = 10.0;
const _maxLowLikelihoodShare = 0.20;

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'Usage: dart run tool/datasets/rehab24_6/domain_gap.dart '
      '<dataset fixtures dir> <developer fixtures dir>',
    );
    exitCode = 64;
    return;
  }
  try {
    stdout.write(_run(Directory(args[0]), Directory(args[1])));
  } on FormatException catch (e) {
    stderr.writeln('domain_gap: ${e.message}');
    exitCode = 1;
  }
}

ExerciseDefinition _exercise(String id) => ExerciseDefinition.fromJson(
  jsonDecode(File('../../assets/exercises/$id.json').readAsStringSync())
      as Map<String, Object?>,
);

/// A tuning recording: its MediaPipe fixture and its mocap fixture (null
/// when every rep had a mocap error).
typedef _Recording = ({String id, PoseFixture mp, PoseFixture? mocap});

String _recordingId(PoseFixture f) => f.header.dataset!.recordingId;

/// Tuning recordings of [exercise], and the number of held-out ones skipped.
(List<_Recording>, int) _load(Directory root, String exercise) {
  // Only the header is decoded first; a held-out or other-exercise file's
  // frames are never decoded or measured.
  ({String source, FixtureHeader header}) peek(File f) {
    final source = f.readAsStringSync();
    final json = jsonDecode(source) as Map<String, Object?>;
    return (
      source: source,
      header: FixtureHeader.fromJson(json['header']! as Map<String, Object?>),
    );
  }

  PoseFixture tuning(String source) {
    final fixture = PoseFixture.decode(source);
    if (TakeSet.of(fixture) != TakeSet.tuning) {
      throw FormatException(
        'Header and split disagree: ${fixture.header.notes}',
      );
    }
    return fixture;
  }

  List<File> files(String sub) =>
      Directory('${root.path}/$sub')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  final mocap = <String, PoseFixture>{};
  for (final f in files('mocap')) {
    final p = peek(f);
    if (p.header.exercise != exercise) continue;
    if (p.header.dataset?.set != EvaluationSet.tuning) continue;
    final m = tuning(p.source);
    mocap[_recordingId(m)] = m;
  }
  final out = <_Recording>[];
  var skipped = 0;
  for (final f in files('mediapipe')) {
    final p = peek(f);
    if (p.header.exercise != exercise) continue;
    if (p.header.dataset?.set != EvaluationSet.tuning) {
      skipped++;
      continue;
    }
    final mp = tuning(p.source);
    final id = _recordingId(mp);
    out.add((id: id, mp: mp, mocap: mocap[id]));
  }
  return (out, skipped);
}

Map<String, Side> _nearSides(Directory root) {
  final file = File('${root.path}/near_side.csv');
  if (!file.existsSync()) {
    throw FormatException(
      '${file.path} not found: run tool/datasets/rehab24_6/near_side.py',
    );
  }
  final lines = file.readAsLinesSync();
  final head = lines.first.split(',');
  final rec = head.indexOf('recording'), side = head.indexOf('near_side');
  if (rec < 0 || side < 0) {
    throw FormatException(
      '${file.path} needs "recording" and "near_side" columns',
    );
  }
  return {
    for (final l in lines.skip(1).where((l) => l.trim().isNotEmpty))
      if (l.split(',')[side].isNotEmpty)
        l.split(',')[rec]: Side.fromName(l.split(',')[side]),
  };
}

String _f(double? v, [int d = 1]) => v?.toStringAsFixed(d) ?? '–';
String _pct(double? v) =>
    v == null || v.isNaN ? '–' : '${(v * 100).toStringAsFixed(1)}%';

String _run(Directory data, Directory developer) {
  final out = StringBuffer();
  final (lunges, lungesSkipped) = _load(data, 'split_squat');
  final (armVw, armSkipped) = _load(data, 'w_to_v_raise');
  final near = _nearSides(data);
  for (final r in lunges) {
    if (!near.containsKey(r.id)) {
      throw FormatException('No near side for lunge recording ${r.id}');
    }
  }
  out
    ..writeln('# D6 domain-gap figures (tool output)')
    ..writeln()
    ..writeln(
      'Tuning subjects only. Lunge (Ex5, side view, camera 18): '
      '${lunges.length} recordings ($lungesSkipped held-out skipped). '
      'Arm VW (Ex2, front view, camera 17): ${armVw.length} recordings '
      '($armSkipped held-out skipped).',
    )
    ..writeln();

  // ---- Step 1 / criterion 1: MediaPipe against mocap. ----
  final kneeNear = JointAngle(const [
    BodyPoint.hip,
    BodyPoint.knee,
    BodyPoint.ankle,
  ], SideSelector.near);
  JointAngle elbow(SideSelector s) => JointAngle(const [
    BodyPoint.shoulder,
    BodyPoint.elbow,
    BodyPoint.wrist,
  ], s);
  final front = MeasureContext(view: CameraView.front);
  MeasureContext side(Side s) =>
      MeasureContext(view: CameraView.side, nearSide: s);

  bool Function(Duration) bothReps(_Recording r) =>
      (t) =>
          insideReps(t, r.mp.labels.reps) &&
          insideReps(t, r.mocap!.labels.reps);

  void pairTable(
    String title,
    List<_Recording> recs,
    Map<String, Measurement> measures,
    MeasureContext Function(_Recording) ctx, {
    int digits = 1,
    String unit = '°',
  }) {
    out
      ..writeln('## $title')
      ..writeln()
      ..writeln(
        '| Measure | Recording | Frames | Median abs. diff ($unit) | '
        'Median diff, MediaPipe − mocap ($unit) | 90th pct abs. diff ($unit) |',
      )
      ..writeln('| --- | --- | --- | --- | --- | --- |');
    for (final MapEntry(key: name, value: m) in measures.entries) {
      final parts = <PairedMeasure>[];
      for (final r in recs) {
        if (r.mocap == null) {
          out.writeln(
            '| $name | ${r.id} | no mocap (all reps erroneous) | | | |',
          );
          continue;
        }
        final p = pairMeasurement(
          estimate: r.mp.frames,
          reference: r.mocap!.frames,
          measurement: m,
          context: ctx(r),
          include: bothReps(r),
        );
        parts.add(p);
        out.writeln(
          '| $name | ${r.id} | ${p.n} | ${_f(p.medianAbsoluteDifference, digits)} | '
          '${_f(p.medianDifference, digits)} | ${_f(p.p90AbsoluteDifference, digits)} |',
        );
      }
      final pooled = PairedMeasure.pooled(parts);
      out.writeln(
        '| **$name** | **pooled** | **${pooled.n}** | '
        '**${_f(pooled.medianAbsoluteDifference, digits)}** | '
        '${_f(pooled.medianDifference, digits)} | '
        '${_f(pooled.p90AbsoluteDifference, digits)} |',
      );
    }
    out.writeln();
  }

  pairTable('Step 1: lunge, near-side knee angle', lunges, {
    'near knee': kneeNear,
  }, (r) => side(near[r.id]!));
  pairTable('Step 1: Arm VW, elbow angles', armVw, {
    'left elbow': elbow(SideSelector.left),
    'right elbow': elbow(SideSelector.right),
  }, (_) => front);

  // Gate: both elbows pooled into one median.
  PairedMeasure pooledOver(
    List<_Recording> recs,
    List<Measurement> ms,
    MeasureContext Function(_Recording) ctx,
  ) => PairedMeasure.pooled([
    for (final r in recs.where((r) => r.mocap != null))
      for (final m in ms)
        pairMeasurement(
          estimate: r.mp.frames,
          reference: r.mocap!.frames,
          measurement: m,
          context: ctx(r),
          include: bothReps(r),
        ),
  ]);
  final gateKnee = pooledOver(lunges, [kneeNear], (r) => side(near[r.id]!));
  final gateElbow = pooledOver(armVw, [
    elbow(SideSelector.left),
    elbow(SideSelector.right),
  ], (_) => front);

  pairTable(
    "Step 1: Arm VW, the app's shoulder-width measures",
    armVw,
    {
      'wrist height (mean)': VerticalOffset(const [
        BodyPoint.shoulder,
        BodyPoint.wrist,
      ], SideSelector.mean),
      'elbow height (mean)': VerticalOffset(const [
        BodyPoint.shoulder,
        BodyPoint.elbow,
      ], SideSelector.mean),
      'elbow height difference (abs.)': LeftRightDifference(
        VerticalOffset(const [BodyPoint.shoulder, BodyPoint.elbow], null),
        absolute: true,
      ),
    },
    (_) => front,
    digits: 3,
    unit: 'sw',
  );

  // ---- Criterion 2 and step 3: likelihood. ----
  Set<Joint> lungeNeeded(Side s) => {
    BodyPoint.hip.joint(s),
    BodyPoint.knee.joint(s),
    BodyPoint.ankle.joint(s),
  };
  final armNeeded = {
    for (final s in Side.values)
      for (final p in [BodyPoint.shoulder, BodyPoint.elbow, BodyPoint.wrist])
        p.joint(s),
  };

  LikelihoodShare likelihoodTable(
    String title,
    List<_Recording> recs,
    Set<Joint> Function(_Recording) needed,
  ) {
    out
      ..writeln('## $title')
      ..writeln()
      ..writeln(
        '| Recording | Frames | Below 0.5 (all frames) | Share | '
        'Rep frames | Below 0.5 (rep frames) | Share |',
      )
      ..writeln('| --- | --- | --- | --- | --- | --- | --- |');
    final all = <LikelihoodShare>[], reps = <LikelihoodShare>[];
    for (final r in recs) {
      final a = lowLikelihoodShare(r.mp.frames, needed(r));
      final b = lowLikelihoodShare(
        r.mp.frames,
        needed(r),
        include: (t) => insideReps(t, r.mp.labels.reps),
      );
      all.add(a);
      reps.add(b);
      out.writeln(
        '| ${r.id} | ${a.frames} | ${a.below} | ${_pct(a.share)} | '
        '${b.frames} | ${b.below} | ${_pct(b.share)} |',
      );
    }
    final pa = LikelihoodShare.pooled(all), pb = LikelihoodShare.pooled(reps);
    out
      ..writeln(
        '| **pooled** | **${pa.frames}** | **${pa.below}** | '
        '**${_pct(pa.share)}** | ${pb.frames} | ${pb.below} | ${_pct(pb.share)} |',
      )
      ..writeln()
      ..writeln('Per landmark, pooled over all frames (frames below 0.5):')
      ..writeln();
    final byJoint = pa.belowByJoint.entries.toList()
      ..sort((x, y) => x.key.index.compareTo(y.key.index));
    for (final MapEntry(:key, :value) in byJoint) {
      out.writeln(
        '- ${key.name}: $value (${_pct(pa.frames == 0 ? null : value / pa.frames)})',
      );
    }
    out.writeln();
    return pa;
  }

  final lowLunge = likelihoodTable(
    'Criterion 2: lunge, near-side hip, knee and ankle below 0.5',
    lunges,
    (r) => lungeNeeded(near[r.id]!),
  );
  final lowArm = likelihoodTable(
    'Criterion 2: Arm VW, both shoulders, elbows and wrists below 0.5',
    armVw,
    (_) => armNeeded,
  );

  out
    ..writeln('## Step 3: side-view plausibility check with MediaPipe z')
    ..writeln()
    ..writeln(
      'Near side from the mocap toes (near_side.py). The check passes when '
      'the near shoulder and hip are closer than the far ones.',
    )
    ..writeln()
    ..writeln(
      '| Recording | Near side | Rep frames | Passes | Opposite side | '
      'Cannot tell | All frames | Passes |',
    )
    ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- |');
  final depthReps = <DepthCheckCounts>[], depthAll = <DepthCheckCounts>[];
  for (final r in lunges) {
    final s = near[r.id]!;
    final inReps = sideViewDepthCheck(
      r.mp.frames,
      s,
      include: (t) => insideReps(t, r.mp.labels.reps),
    );
    final all = sideViewDepthCheck(r.mp.frames, s);
    depthReps.add(inReps);
    depthAll.add(all);
    out.writeln(
      '| ${r.id} | ${s.name} | ${inReps.frames} | '
      '${_pct(inReps.agree / inReps.frames)} | '
      '${_pct(inReps.opposite / inReps.frames)} | '
      '${_pct(inReps.unknown / inReps.frames)} | ${all.frames} | '
      '${_pct(all.agree / all.frames)} |',
    );
  }
  final dr = DepthCheckCounts.pooled(depthReps);
  final da = DepthCheckCounts.pooled(depthAll);
  out
    ..writeln(
      '| **pooled** | | **${dr.frames}** | **${_pct(dr.agree / dr.frames)}** | '
      '${_pct(dr.opposite / dr.frames)} | ${_pct(dr.unknown / dr.frames)} | '
      '${da.frames} | ${_pct(da.agree / da.frames)} |',
    )
    ..writeln();

  // ---- Step 2: dataset against the developer. ----
  final splitSquat = _exercise('split_squat');
  final wallSlide = _exercise('wall_slide');
  // Header first: the developer's held-out takes are never decoded beyond
  // it, so their frames are not read.
  final devTakes = <({String name, PoseFixture fixture})>[];
  for (final f
      in developer
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path))) {
    final source = f.readAsStringSync();
    final json = jsonDecode(source) as Map<String, Object?>;
    final h = FixtureHeader.fromJson(json['header']! as Map<String, Object?>);
    final day = DateTime.utc(
      h.recordedAt.year,
      h.recordedAt.month,
      h.recordedAt.day,
    );
    if (day != _developerDay ||
        h.dataset != null ||
        TakeSet.fromNotes(h.notes) != TakeSet.tuning) {
      continue;
    }
    devTakes.add((
      name: f.uri.pathSegments.last,
      fixture: PoseFixture.decode(source),
    ));
  }

  String summary(List<double?> values, [int d = 1]) {
    final v = values.whereType<double>().toList();
    if (v.isEmpty) return '0 | – | – | –';
    return '${v.length} | ${_f(median(v), d)} | '
        '${_f(quantile(v, 0.25), d)}–${_f(quantile(v, 0.75), d)} | '
        '${_f(v.reduce((a, b) => a < b ? a : b), d)}–'
        '${_f(v.reduce((a, b) => a > b ? a : b), d)}';
  }

  final unaligned = <String>[];

  // Lunge against the split squat.
  final dsBottom = <double?>[], dsStand = <double?>[];
  for (final r in lunges) {
    final ex = repExtremes(
      frames: smoothAsApp(r.mp.frames),
      measurement: kneeNear,
      context: side(near[r.id]!),
      windows: labelledRepWindows(r.mp, correct: true),
    );
    dsBottom.addAll(ex.map((e) => e.min));
    dsStand.addAll(ex.map((e) => e.max));
  }
  final devBottom = <double?>[], devStand = <double?>[];
  final splitTakes = devTakes.where(
    (t) => t.fixture.header.exercise == 'split_squat',
  );
  for (final t in splitTakes) {
    final windows = goodRepWindows(exercise: splitSquat, fixture: t.fixture);
    if (windows == null) {
      unaligned.add(t.name);
      continue;
    }
    final ex = repExtremes(
      frames: smoothAsApp(t.fixture.frames),
      measurement: kneeNear,
      context: side(splitSquat.setup.nearSide!),
      windows: windows,
    );
    devBottom.addAll(ex.map((e) => e.min));
    devStand.addAll(ex.map((e) => e.max));
  }
  out
    ..writeln('## Step 2: correct lunges against the developer\'s split squat')
    ..writeln()
    ..writeln(
      'Near-side knee angle (degrees), app smoothing, per rep: bottom = '
      'lowest, standing = highest from 2 s before the rep (not before the '
      'previous rep) to its end. Dataset: correct reps of the tuning '
      'subjects. Developer: good reps of 28 Nov tuning takes '
      '(${splitTakes.map((t) => t.name).join(', ')}).',
    )
    ..writeln()
    ..writeln('| Source | Value | Reps | Median | IQR | Range |')
    ..writeln('| --- | --- | --- | --- | --- | --- |')
    ..writeln('| REHAB24-6 | standing | ${summary(dsStand)} |')
    ..writeln('| Developer | standing | ${summary(devStand)} |')
    ..writeln('| REHAB24-6 | bottom | ${summary(dsBottom)} |')
    ..writeln('| Developer | bottom | ${summary(devBottom)} |')
    ..writeln();

  // Arm VW against the wall slide.
  final wrist = VerticalOffset(const [
    BodyPoint.shoulder,
    BodyPoint.wrist,
  ], SideSelector.mean);
  final elbowH = VerticalOffset(const [
    BodyPoint.shoulder,
    BodyPoint.elbow,
  ], SideSelector.mean);
  final uneven = LeftRightDifference(
    VerticalOffset(const [BodyPoint.shoulder, BodyPoint.elbow], null),
    absolute: true,
  );
  final rows = <String, (List<double?>, List<double?>)>{
    for (final k in [
      'wrist height, lowest',
      'wrist height, highest',
      'elbow height, lowest',
      'elbow height, highest',
      'elbow height difference, highest',
    ])
      k: (<double?>[], <double?>[]),
  };
  void addArm(List<PoseFrame> frames, List<RepWindow> windows, int i) {
    final smoothed = smoothAsApp(frames);
    List<RepExtreme> ex(Measurement m) => repExtremes(
      frames: smoothed,
      measurement: m,
      context: front,
      windows: windows,
    );
    List<double?> pick(Measurement m, bool hi) => [
      for (final e in ex(m)) hi ? e.max : e.min,
    ];
    (i == 0
            ? rows['wrist height, lowest']!.$1
            : rows['wrist height, lowest']!.$2)
        .addAll(pick(wrist, false));
    (i == 0
            ? rows['wrist height, highest']!.$1
            : rows['wrist height, highest']!.$2)
        .addAll(pick(wrist, true));
    (i == 0
            ? rows['elbow height, lowest']!.$1
            : rows['elbow height, lowest']!.$2)
        .addAll(pick(elbowH, false));
    (i == 0
            ? rows['elbow height, highest']!.$1
            : rows['elbow height, highest']!.$2)
        .addAll(pick(elbowH, true));
    (i == 0
            ? rows['elbow height difference, highest']!.$1
            : rows['elbow height difference, highest']!.$2)
        .addAll(pick(uneven, true));
  }

  for (final r in armVw) {
    addArm(r.mp.frames, labelledRepWindows(r.mp, correct: true), 0);
  }
  final wallTakes = devTakes.where(
    (t) => t.fixture.header.exercise == 'wall_slide',
  );
  for (final t in wallTakes) {
    final windows = goodRepWindows(exercise: wallSlide, fixture: t.fixture);
    if (windows == null) {
      unaligned.add(t.name);
      continue;
    }
    addArm(t.fixture.frames, windows, 1);
  }
  out
    ..writeln(
      "## Step 2: correct Arm VW reps against the developer's wall slide",
    )
    ..writeln()
    ..writeln(
      'Shoulder widths (sw), app smoothing, per rep, over the same span as '
      'above. Heights are above the shoulders (mean of both sides); the '
      "difference is the wall slide's uneven_elbow_height measure. Dataset: "
      'correct reps of the tuning subjects. Developer: good reps of 28 Nov '
      'tuning takes (${wallTakes.map((t) => t.name).join(', ')}).',
    )
    ..writeln()
    ..writeln('| Value | Source | Reps | Median | IQR | Range |')
    ..writeln('| --- | --- | --- | --- | --- | --- |');
  for (final MapEntry(:key, :value) in rows.entries) {
    out
      ..writeln('| $key | REHAB24-6 | ${summary(value.$1, 2)} |')
      ..writeln('| $key | Developer | ${summary(value.$2, 2)} |');
  }
  out.writeln();
  if (unaligned.isNotEmpty) {
    out
      ..writeln(
        'Developer takes left out (the app does not count the script\'s '
        'reps, so good reps cannot be found by position): '
        '${unaligned.join(', ')}.',
      )
      ..writeln();
  }

  // ---- Gate. ----
  bool met(double? v, double limit) => v != null && v <= limit;
  final c1k = met(gateKnee.medianAbsoluteDifference, _maxMedianAngleDiff);
  final c1e = met(gateElbow.medianAbsoluteDifference, _maxMedianAngleDiff);
  final c2l = met(lowLunge.share, _maxLowLikelihoodShare);
  final c2a = met(lowArm.share, _maxLowLikelihoodShare);
  String yn(bool b) => b ? 'met' : 'not met';
  out
    ..writeln('## Gate (pre-registration section 5)')
    ..writeln()
    ..writeln('| Criterion | Value | Limit | |')
    ..writeln('| --- | --- | --- | --- |')
    ..writeln(
      '| 1. Lunge near knee, median abs. diff (${gateKnee.n} frames) | '
      '${_f(gateKnee.medianAbsoluteDifference)}° | ≤ 10° | ${yn(c1k)} |',
    )
    ..writeln(
      '| 1. Arm VW elbows pooled, median abs. diff (${gateElbow.n} frames) | '
      '${_f(gateElbow.medianAbsoluteDifference)}° | ≤ 10° | ${yn(c1e)} |',
    )
    ..writeln(
      '| 2. Lunge, frames with a needed landmark below 0.5 | '
      '${_pct(lowLunge.share)} | ≤ 20% | ${yn(c2l)} |',
    )
    ..writeln(
      '| 2. Arm VW, frames with a needed landmark below 0.5 | '
      '${_pct(lowArm.share)} | ≤ 20% | ${yn(c2a)} |',
    )
    ..writeln()
    ..writeln(
      'All four met: ${c1k && c1e && c2l && c2a ? 'yes' : 'no'}. The '
      'decision (go or stop) is the developer\'s, recorded in the note.',
    );
  return out.toString();
}
