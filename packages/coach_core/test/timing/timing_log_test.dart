import 'dart:convert';

import 'package:coach_core/coach_core.dart';
import 'package:coach_core/evaluation.dart';
import 'package:test/test.dart';

Duration ms(num v) => Duration(microseconds: (v * 1000).round());

void main() {
  TimingRecorder recorder() => TimingRecorder(
    exerciseId: 'wall_slide',
    startedAt: DateTime.utc(2026, 11, 29, 9, 30, 5, 123),
    buildMode: 'profile',
  );

  group('TimingRecorder (O2)', () {
    test('camera start: first frame and first pose after the tap', () {
      final r = recorder()..cameraStartRequested(ms(100), trigger: 'setup');
      r
        ..frameDelivered(ms(900))
        ..frameProcessed(
          ms(930),
          hasPose: false,
          detectorLatency: ms(25),
          coaching: false,
        )
        ..frameDelivered(ms(940))
        ..frameProcessed(
          ms(970),
          hasPose: true,
          detectorLatency: ms(25),
          coaching: false,
        )
        ..frameProcessed(
          ms(1000),
          hasPose: true,
          detectorLatency: ms(25),
          coaching: false,
        );
      final c = r.cameraStarts.single;
      expect(c.firstFrameAt, ms(900));
      expect(c.firstPoseAt, ms(970));

      // A resume starts a new entry; the first one keeps its times.
      r
        ..cameraStartRequested(ms(5000), trigger: 'resume')
        ..frameDelivered(ms(5400));
      expect(r.cameraStarts.last.firstFrameAt, ms(5400));
      expect(r.cameraStarts.last.firstPoseAt, isNull);
      expect(r.cameraStarts.first.firstFrameAt, ms(900));
    });

    test('a resume before the first frame (the iOS permission prompt) '
        'stays part of the first start', () {
      final r = recorder()
        ..cameraStartRequested(ms(100), trigger: 'setup')
        ..cameraStartRequested(ms(4000), trigger: 'resume')
        ..frameDelivered(ms(4600));
      expect(r.cameraStarts.single.trigger, 'setup');
      expect(r.cameraStarts.single.firstFrameAt, ms(4600));
    });

    test('frames are counted per whole second from the first frame, drops '
        'in the second of the delivery before them', () {
      final r = recorder()..cameraStartRequested(Duration.zero, trigger: 's');
      for (final t in [500, 533, 566, 1499]) {
        r
          ..frameDelivered(ms(t))
          ..frameProcessed(
            ms(t + 20),
            hasPose: t != 533,
            detectorLatency: ms(20),
            coaching: t == 566,
          );
      }
      r
        ..frameDelivered(ms(1501))
        ..frameDropped(ms(1502));
      final s = r.seconds;
      expect([for (final x in s) x.second], [0, 1]);
      expect(s[0].delivered, 4);
      // 1499 + 20 ms of detection lands in second 1 (from 500 ms).
      expect(s[0].processed, 3);
      expect(s[0].withPose, 2);
      expect(s[0].coaching, isTrue);
      expect(s[1].processed, 1);
      expect(s[1].delivered, 1);
      expect(s[1].dropped, 1);
      expect(s[0].detector, ms(60));
    });

    test('speech start is matched to the latest unstarted utterance with '
        'the same text; others are ignored', () {
      final r = recorder();
      SpeechTiming say(String text, num at) => SpeechTiming(
        kind: SpeechKind.count,
        text: text,
        capturedAt: ms(at - 40),
        decidedAt: ms(at),
      );
      final one = say('1', 1000);
      final two = say('2', 3000);
      final dropped = say('3', 5000);
      r
        ..speechRequested(one)
        ..speechRequested(two)
        ..speechRequested(dropped)
        ..speechStarted('Start', ms(10))
        ..speechStarted('1', ms(1200))
        ..speechStarted('2', ms(3150));
      expect(one.captureToStart, ms(240));
      expect(one.decisionToStart, ms(200));
      expect(two.decisionToStart, ms(150));
      expect(dropped.startedAt, isNull);
    });

    test('JSON round trip keeps every field; file name from the UTC start', () {
      final r = recorder()
        ..cameraStartRequested(ms(1), trigger: 'setup')
        ..frameDelivered(ms(2.5))
        ..frameDropped(ms(2.6))
        ..frameProcessed(
          ms(30.25),
          hasPose: true,
          detectorLatency: ms(27.75),
          coaching: true,
        )
        ..speechRequested(
          SpeechTiming(
            kind: SpeechKind.cue,
            text: 'Wait. Keep your elbows level.',
            rep: 7,
            lastRep: false,
            capturedAt: ms(20),
            decidedAt: ms(31),
          ),
        )
        ..speechStarted('Wait. Keep your elbows level.', ms(300.5));
      final json = jsonDecode(jsonEncode(r.toJson())) as Map<String, Object?>;
      expect(json['format'], timingLogFormat);
      expect(json.containsKey('landmarks'), isFalse);
      final log = TimingLog.fromJson(json);
      final expected = TimingLog.of(r);
      expect(log.exerciseId, 'wall_slide');
      expect(log.buildMode, 'profile');
      expect(log.startedAt, r.startedAt);
      expect(log.cameraStarts.single.toJson(), r.cameraStarts.single.toJson());
      expect(log.speech.single.toJson(), r.speech.single.toJson());
      expect(
        [for (final s in log.seconds) s.toJson()],
        [for (final s in expected.seconds) s.toJson()],
      );
      expect(r.fileName, 'timing_wall_slide_20261129T093005Z.json');
    });

    test('refuses files that are not timing logs', () {
      expect(
        () => TimingLog.fromJson({'format': 'pose-fixture'}),
        throwsFormatException,
      );
      expect(
        () => TimingLog.fromJson({'format': timingLogFormat, 'version': 99}),
        throwsFormatException,
      );
    });
  });

  group('TimingSummary', () {
    test('nearest-rank percentile', () {
      final v = [for (var i = 1; i <= 10; i++) i * 10.0];
      expect(percentile(v, 0.9), 90);
      expect(percentile(v, 0.5), 50);
      expect(percentile([5.0], 0.9), 5);
      expect(percentile(const [], 0.9), isNull);
    });

    TimingLog logWith({
      List<SpeechTiming> speech = const [],
      int seconds = 0,
      int Function(int s)? fps,
      int dropsPerSecond = 0,
    }) {
      final r = recorder()..cameraStartRequested(Duration.zero, trigger: 'x');
      speech.forEach(r.speechRequested);
      for (var s = 0; s < seconds; s++) {
        final n = fps?.call(s) ?? 30;
        for (var i = 0; i < n; i++) {
          final at = Duration(seconds: s) + ms(i * 1000 / n);
          r
            ..frameDelivered(at)
            ..frameProcessed(
              at,
              hasPose: true,
              detectorLatency: ms(20),
              coaching: true,
            );
        }
        for (var d = 0; d < dropsPerSecond; d++) {
          r.frameDropped(Duration(seconds: s));
        }
      }
      return TimingLog.of(r);
    }

    test('cue and count delays: median, P90 and max from started speech '
        'only; unstarted counted apart', () {
      SpeechTiming cue(num decided, num? started) => SpeechTiming(
        kind: SpeechKind.cue,
        text: 'c',
        capturedAt: ms(decided - 50),
        decidedAt: ms(decided),
        startedAt: started == null ? null : ms(started),
      );
      final summary = TimingSummary([
        logWith(
          speech: [
            for (var i = 1; i <= 10; i++) cue(i * 1000, i * 1000 + i * 10),
            cue(20000, null),
            SpeechTiming(
              kind: SpeechKind.count,
              text: '1',
              capturedAt: ms(0),
              decidedAt: ms(10),
              startedAt: ms(110),
            ),
          ],
        ),
      ]);
      final decided = summary.decisionToStart(SpeechKind.cue);
      expect(decided.n, 10);
      expect(decided.median, 55);
      expect(decided.p90, 90);
      expect(decided.max, 100);
      expect(summary.captureToStart(SpeechKind.cue).max, 150);
      expect(summary.neverStarted(SpeechKind.cue), 1);
      expect(summary.decisionToStart(SpeechKind.count).values, [100]);
      expect(summary.neverStarted(SpeechKind.count), 0);
    });

    test('fps per 10 s: a warm-up drop shows in the windows, partial '
        'windows are marked and left out of min and median', () {
      // 25 s: 29 fps for 10 s, then 20 fps, the last 5 s partial.
      final log = logWith(seconds: 25, fps: (s) => s < 10 ? 29 : 20);
      final w = TimingSummary.windows(log);
      expect([for (final x in w) x.fps], [29, 20, 20]);
      expect([for (final x in w) x.full], [true, true, false]);
      expect([for (final x in w) x.seconds], [10, 10, 5]);
      final md = TimingSummary([log]).toMarkdown();
      expect(md, contains('29.0, 20.0, 20.0*'));
      expect(md, contains('min 20.0 fps, median 24.5 fps'));
    });

    test('windows not wholly in coaching are shown but left out of min '
        'and median (NF-1 is during coaching)', () {
      final r = recorder()..cameraStartRequested(Duration.zero, trigger: 'x');
      for (var sec = 0; sec < 31; sec++) {
        // Framing for the first 5 s, at 10 fps; coaching after, at 25.
        final framing = sec < 5;
        final n = framing ? 10 : 25;
        for (var i = 0; i < n; i++) {
          final at = Duration(seconds: sec) + ms(i * 1000 / n);
          r
            ..frameDelivered(at)
            ..frameProcessed(
              at,
              hasPose: true,
              detectorLatency: ms(20),
              coaching: !framing,
            );
        }
      }
      final w = TimingSummary.windows(TimingLog.of(r));
      expect([for (final x in w) x.fps], [17.5, 25, 25, 25]);
      expect([for (final x in w) x.full], [false, true, true, false]);
      expect(
        TimingSummary([TimingLog.of(r)]).toMarkdown(),
        contains('2 full coaching windows, min 25.0 fps'),
      );
    });

    test('a start credited before the rep was decided is counted as '
        'negative, never averaged in', () {
      final summary = TimingSummary([
        logWith(
          speech: [
            SpeechTiming(
              kind: SpeechKind.cue,
              text: 'a',
              capturedAt: ms(950),
              decidedAt: ms(1000),
              startedAt: ms(990),
            ),
            SpeechTiming(
              kind: SpeechKind.cue,
              text: 'b',
              capturedAt: ms(1950),
              decidedAt: ms(2000),
              startedAt: ms(2300),
            ),
          ],
        ),
      ]);
      expect(summary.negative(SpeechKind.cue), 1);
      expect(summary.decisionToStart(SpeechKind.cue).values, [300]);
      expect(summary.captureToStart(SpeechKind.cue).values, [350]);
    });

    test('a window ending on the last second is partial', () {
      final w = TimingSummary.windows(logWith(seconds: 10));
      expect(w.single.full, isFalse);
    });

    test('dropped frames are summed per window', () {
      final w = TimingSummary.windows(logWith(seconds: 21, dropsPerSecond: 2));
      expect([for (final x in w) x.dropped], [20, 20, 2]);
    });

    test('warns when a log is not from a profile build', () {
      final debug = TimingLog.of(
        TimingRecorder(
          exerciseId: 'x',
          startedAt: DateTime.utc(2026),
          buildMode: 'debug',
        ),
      );
      expect(TimingSummary([debug]).toMarkdown(), contains('Warning'));
      expect(
        TimingSummary([logWith()]).toMarkdown(),
        isNot(contains('Warning')),
      );
    });
  });
}
