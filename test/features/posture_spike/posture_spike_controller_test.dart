import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/posture_spike/posture_spike_controller.dart';
import 'package:posture_coach/features/posture_spike/posture_spike_screen.dart';

import '../../support/coaching_fakes.dart';

Landmark p(double x, double y, [double z = 0, double likelihood = 1]) =>
    Landmark(x: x, y: y, z: z, likelihood: likelihood);

/// Side view, facing image-right, with [side] nearest the camera by depth
/// (smaller z), unless [depthNear] says otherwise. The [side] ear sits
/// [forward] px ahead of and 40 px above the [side] shoulder; torso 200 px.
/// The far shoulder and hip sit 10 px behind, for the depth check (D13).
PoseFrame pose(
  Duration at, {
  Side side = Side.left,
  Side? depthNear,
  bool farHidden = false,
  double forward = 40,
}) {
  Joint j(Side s, String name) => Joint.values.byName(
    '${s.name}${name[0].toUpperCase()}'
    '${name.substring(1)}',
  );
  double z(Side s) => s == (depthNear ?? side) ? -100 : 100;
  final far = side.other;
  return PoseFrame(
    timestamp: at,
    imageWidth: 480,
    imageHeight: 640,
    landmarks: {
      Joint.nose: p(200 + forward + 40, 150),
      j(side, 'ear'): p(200 + forward, 160),
      j(side, 'shoulder'): p(200, 200, z(side)),
      j(side, 'hip'): p(200, 400, z(side)),
      j(far, 'shoulder'): p(190, 200, z(far), farHidden ? 0.2 : 1),
      j(far, 'hip'): p(190, 400, z(far), farHidden ? 0.2 : 1),
    },
  );
}

void main() {
  late FakePoseSource source;
  late FakeSpeaker speaker;
  late PostureSpikeController c;
  var clock = Duration.zero;

  setUp(() {
    source = FakePoseSource();
    speaker = FakeSpeaker();
    c = PostureSpikeController(
      source: source,
      speaker: speaker,
      countdownSeconds: 5,
      clock: () => DateTime(2026, 11, 27, 8, 5),
    );
    clock = Duration.zero;
  });

  tearDown(() => c.dispose());

  /// Emits frames at 30 fps for [length]; [frame] builds each one.
  void emitFor(Duration length, [PoseFrame? Function(Duration at)? frame]) {
    final end = clock + length;
    while (clock < end) {
      source.emit(clock, (frame ?? pose)(clock));
      clock += const Duration(milliseconds: 33);
    }
  }

  Future<void> countDown(WidgetTester tester) async {
    for (var i = 0; i < c.countdownSeconds; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  testWidgets('counts down, captures 3 s, then records and speaks the result', (
    tester,
  ) async {
    await c.start();
    c.startTrial();
    expect(c.stage, PostureSpikeStage.countdown);
    expect(speaker.said.single, startsWith('Measuring in 5 seconds'));
    // Frames during the countdown are not captured.
    emitFor(const Duration(seconds: 1), (at) => pose(at, forward: 0));
    await countDown(tester);
    expect(speaker.said, contains('Hold still.'));
    expect(c.stage, PostureSpikeStage.capturing);

    emitFor(const Duration(milliseconds: 3100));

    expect(c.stage, PostureSpikeStage.idle);
    final t = c.trials.single;
    expect(t.number, 1);
    expect(t.placement, PhonePlacement.leftInPlace);
    expect(t.nearSide, Side.left);
    expect(t.result.headAngle.median, closeTo(45, 1e-6));
    expect(t.result.headAngle.frames, inInclusiveRange(90, 92));
    expect(speaker.said.last, 'Done. Head angle 45.');
  });

  testWidgets('an unmeasurable capture is recorded but not summarised', (
    tester,
  ) async {
    await c.start();
    c.startTrial();
    await countDown(tester);
    emitFor(const Duration(milliseconds: 3100), (_) => null);

    expect(c.trials.single.result.headAngle.usable, isFalse);
    expect(speaker.said.last, startsWith('Could not measure'));
    expect(c.headSummary(PhonePlacement.leftInPlace, Side.left), isNull);
  });

  testWidgets('summarises usable trials per phone placement', (tester) async {
    await c.start();
    Future<void> trial(PhonePlacement placement, double forward) async {
      c.setPlacement(placement);
      c.startTrial();
      await countDown(tester);
      emitFor(
        const Duration(milliseconds: 3100),
        (at) => pose(at, forward: forward),
      );
    }

    // Ear 40 px up and 0 / 40 px forward: 90 and 45 degrees.
    await trial(PhonePlacement.leftInPlace, 0);
    await trial(PhonePlacement.leftInPlace, 40);
    await trial(PhonePlacement.replaced, 40);

    final fixed = c.headSummary(PhonePlacement.leftInPlace, Side.left)!;
    expect(fixed.n, 2);
    expect(fixed.mean, closeTo(67.5, 1e-6));
    expect(c.headSummary(PhonePlacement.replaced, Side.left), isNull);
    expect(c.report(), contains('3 | replaced | left |'));
  });

  testWidgets('never pools trials taken with different near sides', (
    tester,
  ) async {
    await c.start();
    Future<void> trial(Side side) async {
      c.setNearSide(side);
      c.startTrial();
      await countDown(tester);
      emitFor(const Duration(milliseconds: 3100), (at) => pose(at, side: side));
    }

    await trial(Side.left);
    await trial(Side.right);
    expect(c.headSummary(PhonePlacement.leftInPlace, Side.left), isNull);
    expect(c.headSummary(PhonePlacement.leftInPlace, Side.right), isNull);
    await trial(Side.left);
    expect(c.headSummary(PhonePlacement.leftInPlace, Side.left)!.n, 2);
  });

  testWidgets('frames whose depth puts the other side nearest are not '
      'measured (D13)', (tester) async {
    await c.start();
    c.startTrial();
    await countDown(tester);
    emitFor(
      const Duration(milliseconds: 3100),
      (at) => pose(at, depthNear: Side.right),
    );
    final head = c.trials.single.result.headAngle;
    expect(head.frames, greaterThan(80));
    expect(head.measurable, 0);
    expect(c.trials.single.issues, {
      PostureFrameIssue.depthOtherSide: head.frames,
    });
    expect(speaker.said.last, startsWith('Could not measure'));
  });

  testWidgets('a hidden far side is reported as the reason', (tester) async {
    await c.start();
    c.startTrial();
    await countDown(tester);
    emitFor(
      const Duration(milliseconds: 3100),
      (at) => pose(at, farHidden: true),
    );
    final t = c.trials.single;
    expect(t.issues, {
      PostureFrameIssue.depthUnknown: t.result.headAngle.frames,
    });
    expect(c.liveIssue, PostureFrameIssue.depthUnknown);
    expect(c.report(), contains('not measured: depthUnknown 9'));
  });

  group('3-capture check', () {
    Future<void> capture(
      WidgetTester tester, [
      PoseFrame? Function(Duration)? f,
    ]) async {
      await countDown(tester);
      emitFor(const Duration(milliseconds: 3100), f);
    }

    testWidgets('runs three captures by itself and records their average', (
      tester,
    ) async {
      await c.start();
      c.setCheckMode(true);
      c.startTrial();
      expect(speaker.said.last, startsWith('Posture check, 3 captures'));
      await capture(tester, (at) => pose(at, forward: 0)); // 90 degrees
      expect(c.stage, PostureSpikeStage.countdown);
      expect(c.checkCapturesDone, 1);
      expect(speaker.said.last, startsWith('Capture 1 of 3 done'));
      await capture(tester); // 45
      await capture(tester); // 45
      expect(c.stage, PostureSpikeStage.idle);
      expect(c.checkRunning, isFalse);
      final check = c.checks.single;
      expect(check.trialNumbers, [1, 2, 3]);
      expect(check.check.headAngle, closeTo(60, 1e-3));
      expect(speaker.said.last, 'Check done. Head angle 60.');
      expect(
        c.report(),
        contains('1 | 2026-11-27 08:05 | leftInPlace | left | 1,2,3 | 60.0 |'),
      );
    });

    testWidgets('a check with an unmeasurable capture has no value', (
      tester,
    ) async {
      await c.start();
      c.setCheckMode(true);
      c.startTrial();
      await capture(tester);
      await capture(tester, (_) => null);
      await capture(tester);
      expect(c.checks.single.check.headAngle, isNull);
      expect(c.checks.single.check.usableCaptures, 2);
      expect(speaker.said.last, startsWith('Check incomplete: 2 of 3'));
    });

    testWidgets('cancelling mid-check records no check but keeps captures', (
      tester,
    ) async {
      await c.start();
      c.setCheckMode(true);
      c.startTrial();
      await capture(tester);
      await tester.pump(const Duration(seconds: 1));
      c.cancelTrial();
      await countDown(tester);
      emitFor(const Duration(seconds: 4));
      expect(c.checks, isEmpty);
      expect(c.trials, hasLength(1));
      expect(c.checkRunning, isFalse);

      // A new check starts from its first capture.
      c.startTrial();
      await capture(tester);
      await capture(tester);
      await capture(tester);
      expect(c.checks.single.trialNumbers, [2, 3, 4]);
    });

    testWidgets('a trial a check averaged cannot be deleted; clearing '
        'removes checks too', (tester) async {
      await c.start();
      c.setCheckMode(true);
      c.startTrial();
      for (var i = 0; i < 3; i++) {
        await capture(tester);
      }
      c.deleteLastTrial();
      expect(c.trials, hasLength(3));
      c.clearTrials();
      expect(c.trials, isEmpty);
      expect(c.checks, isEmpty);
    });

    testWidgets('check summaries keep phone placements apart', (tester) async {
      await c.start();
      c.setCheckMode(true);
      for (final p in [
        PhonePlacement.leftInPlace,
        PhonePlacement.replaced,
        PhonePlacement.replaced,
      ]) {
        c.setPlacement(p);
        c.startTrial();
        for (var i = 0; i < 3; i++) {
          await capture(tester);
        }
      }
      final report = c.report();
      expect(
        report,
        contains(
          'checks, Phone left in place, left side near: head angle '
          'fewer than 2',
        ),
      );
      expect(
        report,
        contains('checks, Phone re-placed, left side near: head angle n 2'),
      );
    });

    testWidgets('single-capture mode records no check', (tester) async {
      await c.start();
      c.startTrial();
      await capture(tester);
      expect(c.checks, isEmpty);
      expect(c.stage, PostureSpikeStage.idle);
    });

    testWidgets('the mode is locked while measuring', (tester) async {
      await c.start();
      c.startTrial();
      c.setCheckMode(true);
      expect(c.checkMode, isFalse);
      c.cancelTrial();
    });
  });

  testWidgets('reason counts add up to the unmeasured frames', (tester) async {
    await c.start();
    for (final f in <PoseFrame? Function(Duration)>[
      (at) => pose(at, farHidden: true),
      (at) => at.inMilliseconds % 66 < 33 ? pose(at) : null,
      (at) => pose(at, depthNear: Side.right),
    ]) {
      c.startTrial();
      await countDown(tester);
      emitFor(const Duration(milliseconds: 3100), f);
    }
    for (final t in c.trials) {
      final h = t.result.headAngle;
      expect(t.issues.values.fold(0, (a, b) => a + b), h.frames - h.measurable);
    }
  });

  testWidgets('a measurable capture after a failed one reports no reasons', (
    tester,
  ) async {
    await c.start();
    c.startTrial();
    await countDown(tester);
    emitFor(
      const Duration(milliseconds: 3100),
      (at) => pose(at, farHidden: true),
    );
    c.startTrial();
    await countDown(tester);
    emitFor(const Duration(milliseconds: 3100));
    expect(c.trials.first.issues, isNotEmpty);
    expect(c.trials.last.issues, isEmpty);
    expect(c.liveIssue, isNull);
  });

  testWidgets('measures the chosen near side', (tester) async {
    await c.start();
    c.setNearSide(Side.right);
    c.startTrial();
    await countDown(tester);
    emitFor(
      const Duration(milliseconds: 3100),
      (at) => pose(at, side: Side.right),
    );
    expect(c.trials.single.nearSide, Side.right);
    expect(c.trials.single.result.headAngle.median, closeTo(45, 1e-6));
  });

  testWidgets('cancelling the countdown records nothing', (tester) async {
    await c.start();
    c.startTrial();
    await tester.pump(const Duration(seconds: 2));
    c.cancelTrial();
    await countDown(tester);
    emitFor(const Duration(seconds: 4));
    expect(c.stage, PostureSpikeStage.idle);
    expect(c.trials, isEmpty);
  });

  testWidgets('settings are locked while a trial runs', (tester) async {
    await c.start();
    c.startTrial();
    c.setNearSide(Side.right);
    c.setPlacement(PhonePlacement.replaced);
    expect(c.nearSide, Side.left);
    expect(c.placement, PhonePlacement.leftInPlace);
    c.cancelTrial();
  });

  testWidgets('the screen starts the front camera and runs a trial', (
    tester,
  ) async {
    final screenSource = FakePoseSource();
    await tester.pumpWidget(
      MaterialApp(
        home: PostureSpikeScreen(source: screenSource, speaker: FakeSpeaker()),
      ),
    );
    await tester.pump();
    expect(screenSource.running, isTrue);
    await tester.tap(find.byKey(const Key('measure')));
    await tester.pump();
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.byKey(const Key('measure')));
    await tester.pump();
    expect(find.text('Measure'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
