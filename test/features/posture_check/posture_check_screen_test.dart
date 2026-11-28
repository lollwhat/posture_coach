/// The posture check flow (HE-5, D31): privacy note (ON-3), setup, three
/// captures with retakes, the result wording (NF-6, D32), storage (NF-4)
/// and the trend flag.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posture_coach/features/coaching/coaching_providers.dart';
import 'package:posture_coach/features/history/history_providers.dart';
import 'package:posture_coach/features/history/user_data_store.dart';
import 'package:posture_coach/features/intake/programme_content.dart';
import 'package:posture_coach/features/onboarding/onboarding_controller.dart';
import 'package:posture_coach/features/onboarding/onboarding_record.dart';
import 'package:posture_coach/features/onboarding/settings_repository.dart';
import 'package:posture_coach/features/posture_check/posture_check_controller.dart';
import 'package:posture_coach/features/posture_check/posture_check_screen.dart';

import '../../support/coaching_fakes.dart';

final _now = DateTime(2026, 11, 28, 10);

Landmark _l(double x, double y, [double z = 0]) =>
    Landmark(x: x, y: y, z: z, likelihood: 1);

/// A plausible left-near side view facing image-right: head angle
/// [degrees], shoulder 16 px ahead of the hip (about 0.08 torso lengths).
PoseFrame sideView(Duration t, {double degrees = 52, bool depth = true}) {
  const sx = 216.0, sy = 200.0;
  final rise = 40 * math.tan(degrees * math.pi / 180);
  final z = depth ? -100.0 : 0.0;
  return PoseFrame(
    timestamp: t,
    imageWidth: 480,
    imageHeight: 640,
    landmarks: {
      Joint.nose: _l(sx + 80, sy - rise - 10),
      Joint.leftEar: _l(sx + 40, sy - rise),
      Joint.leftShoulder: _l(sx, sy, z),
      Joint.leftHip: _l(200, 400, z),
      Joint.rightShoulder: _l(206, 200, -z),
      Joint.rightHip: _l(190, 400, -z),
    },
  );
}

/// [f] rotated 180 degrees in the image: the phone upside down.
PoseFrame upsideDown(PoseFrame f) => PoseFrame(
  timestamp: f.timestamp,
  imageWidth: f.imageWidth,
  imageHeight: f.imageHeight,
  landmarks: {
    for (final MapEntry(:key, :value) in f.landmarks.entries)
      key: Landmark(
        x: 480 - value.x,
        y: 640 - value.y,
        z: value.z,
        likelihood: value.likelihood,
      ),
  },
);

SavedPostureCheck saved(
  double head, {
  required int daysAgo,
  Side side = Side.left,
}) => SavedPostureCheck(
  checkedAt: _now.subtract(Duration(days: daysAgo)),
  nearSide: side,
  captures: 3,
  values: {
    PostureMeasure.headAngle: head,
    PostureMeasure.shoulderAheadOfHip: 0.07,
  },
);

String shippedContent() => File(postureCheckAsset).readAsStringSync();

String trendOnContent() {
  final json = jsonDecode(shippedContent()) as Map<String, Object?>;
  json['trend'] = {'enabled': true, 'noiseDegrees': 3.2};
  return jsonEncode(json);
}

void main() {
  late FakePoseSource source;
  late FakeSpeaker speaker;
  late UserDataStore store;
  late InMemorySettingsRepository settings;
  late int done;
  var clock = Duration.zero;

  Future<void> pumpCheck(
    WidgetTester tester, {
    bool privacySeen = true,
    String? content,
    List<SavedPostureCheck> earlier = const [],
  }) async {
    source = FakePoseSource();
    speaker = FakeSpeaker();
    store = InMemoryUserDataStore();
    for (final c in earlier) {
      await store.savePostureCheck(c);
    }
    final record = OnboardingRecord(
      disclaimerAccepted: true,
      adultConfirmed: true,
      privacyAcknowledged: privacySeen,
    );
    settings = InMemorySettingsRepository(record);
    done = 0;
    clock = Duration.zero;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          poseSourceFactoryProvider.overrideWithValue(() => source),
          speakerFactoryProvider.overrideWithValue(() => speaker),
          userDataStoreProvider.overrideWithValue(store),
          settingsRepositoryProvider.overrideWithValue(settings),
          initialOnboardingProvider.overrideWithValue(record),
          clockProvider.overrideWithValue(() => _now),
          assetReaderProvider.overrideWithValue(
            (path) async => path == postureCheckAsset
                ? content ?? shippedContent()
                : File(path).readAsStringSync(),
          ),
        ],
        child: MaterialApp(home: PostureCheckScreen(onDone: () => done++)),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Runs out the countdown, then feeds a 3-second capture of [frame].
  Future<void> capture(
    WidgetTester tester,
    PoseFrame Function(Duration) frame,
  ) async {
    for (var i = 0; i < PostureCheckController.countdownSeconds; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.textContaining('hold still'), findsOneWidget);
    final end = clock + const Duration(seconds: 3);
    for (; clock <= end; clock += const Duration(milliseconds: 40)) {
      source.emit(clock, frame(clock));
    }
    // A gap before the next capture, as walking away would leave.
    clock += const Duration(seconds: 1);
    await tester.pumpAndSettle();
  }

  Future<void> startCheck(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('posture_start')));
    await tester.pump();
    expect(source.running, isTrue, reason: 'front camera on (D14)');
  }

  List<String> allText(WidgetTester tester) => [
    for (final t in tester.widgetList<Text>(find.byType(Text)))
      t.data ?? t.textSpan?.toPlainText() ?? '',
  ];

  testWidgets('three captures give a result with plain values, saved with '
      'no image or landmark (HE-5, NF-4)', (tester) async {
    await pumpCheck(tester);
    expect(find.textContaining('camera at the top'), findsOneWidget);
    expect(find.textContaining('about 2.5 m'), findsOneWidget);
    expect(find.textContaining('left side towards the phone'), findsWidgets);
    await startCheck(tester);
    for (var i = 1; i <= 3; i++) {
      await capture(tester, (t) => sideView(t));
    }

    expect(find.text('Head angle 52°.'), findsOneWidget);
    expect(
      find.text('Shoulder position: 0.08 torso lengths ahead of the hip.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('posture_first')), findsOneWidget);
    expect(find.byKey(const ValueKey('posture_explanation')), findsOneWidget);
    expect(source.running, isFalse, reason: 'camera off at the result');

    final stored = (await store.postureChecks()).single;
    expect(stored.captures, 3);
    expect(stored.nearSide, Side.left);
    expect(stored.checkedAt, _now);
    expect(stored[PostureMeasure.headAngle], closeTo(52, 0.01));
    expect(stored.values.keys, {
      PostureMeasure.headAngle,
      PostureMeasure.shoulderAheadOfHip,
    });

    await tester.tap(find.byKey(const ValueKey('posture_done')));
    expect(done, 1);
  });

  testWidgets('the result is compared only with the same side\'s earlier '
      'checks, newest first, with no label, norm or claim (D31, NF-6)', (
    tester,
  ) async {
    await pumpCheck(
      tester,
      earlier: [
        saved(51, daysAgo: 14),
        saved(53, daysAgo: 7),
        saved(70, daysAgo: 3, side: Side.right),
      ],
    );
    await startCheck(tester);
    for (var i = 0; i < 3; i++) {
      await capture(tester, (t) => sideView(t));
    }
    expect(find.text('Your earlier checks: 53°, 51°'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('posture_noise_snapshot')),
      findsOneWidget,
    );
    expect(find.textContaining('70°'), findsNothing);
    final words = allText(tester).join(' ').toLowerCase();
    for (final banned in [
      'good',
      'bad',
      'normal',
      'population',
      'typical',
      'healthy',
      'poor',
      'improv',
      'better',
      'worse',
      'because',
      'exercise',
    ]) {
      expect(words, isNot(contains(banned)), reason: banned);
    }
  });

  testWidgets('no trend while trendEnabled is false, even with earlier '
      'checks (D31: O6 not passed)', (tester) async {
    await pumpCheck(tester, earlier: [saved(51, daysAgo: 7)]);
    await startCheck(tester);
    for (var i = 0; i < 3; i++) {
      await capture(tester, (t) => sideView(t));
    }
    expect(find.byKey(const ValueKey('posture_trend')), findsNothing);
    expect(find.textContaining('changes smaller than'), findsNothing);
  });

  testWidgets('with the trend enabled: a line of the user\'s own checks and '
      'the noise line', (tester) async {
    await pumpCheck(
      tester,
      content: trendOnContent(),
      earlier: [saved(51, daysAgo: 7)],
    );
    await startCheck(tester);
    for (var i = 0; i < 3; i++) {
      await capture(tester, (t) => sideView(t));
    }
    expect(find.byKey(const ValueKey('posture_trend')), findsOneWidget);
    expect(
      find.text(
        'Head angle changes smaller than 3.2° may be measurement noise.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('an upside-down phone is refused with "camera at the top", '
      'then the check goes on after Try again', (tester) async {
    await pumpCheck(tester);
    await startCheck(tester);
    await capture(tester, (t) => upsideDown(sideView(t)));
    const msg = 'Turn your phone so the camera is at the top.';
    expect(find.text(msg), findsOneWidget);
    expect(speaker.said, contains(msg));

    await tester.tap(find.byKey(const ValueKey('posture_try_again')));
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await capture(tester, (t) => sideView(t));
    }
    expect(find.text('Head angle 52°.'), findsOneWidget);
    expect((await store.postureChecks()).single.captures, 3);
  });

  testWidgets('a pose that is not side-on is retaken, not counted', (
    tester,
  ) async {
    await pumpCheck(tester);
    await startCheck(tester);
    await capture(tester, (t) => sideView(t));
    await capture(tester, (t) => sideView(t, depth: false));
    expect(
      find.textContaining('Stand side-on with your left side'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('posture_try_again')), findsOneWidget);
    expect(find.textContaining('Capture 2 of 3'), findsNothing);
    expect(await store.postureChecks(), isEmpty);
  });

  testWidgets('the camera privacy note comes first until seen (ON-3)', (
    tester,
  ) async {
    await pumpCheck(tester, privacySeen: false);
    expect(find.text('Your camera stays private'), findsOneWidget);
    expect(source.starts, 0, reason: 'no camera before the note');
    await tester.tap(find.byKey(const Key('camera-privacy-continue')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('posture_start')), findsOneWidget);
    expect((await settings.loadOnboarding()).privacyAcknowledged, isTrue);
  });

  testWidgets('the side chosen in setup is used and stored', (tester) async {
    await pumpCheck(tester);
    await tester.tap(find.text('Right'));
    await tester.pumpAndSettle();
    expect(find.textContaining('right side towards the phone'), findsWidgets);
    await startCheck(tester);
    // The left-near pose fails the depth check for a right-near check.
    await capture(tester, (t) => sideView(t));
    expect(find.textContaining('right side towards the phone'), findsOneWidget);
  });

  testWidgets('camera access off: says how to turn it on; Try again starts '
      'the countdown (ON-4)', (tester) async {
    await pumpCheck(tester);
    source.denyAccess = true;
    await tester.tap(find.byKey(const ValueKey('posture_start')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Camera access is off'), findsOneWidget);
    source.denyAccess = false;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(source.running, isTrue);
    for (var i = 0; i < 3; i++) {
      await capture(tester, (t) => sideView(t));
    }
    expect(find.text('Head angle 52°.'), findsOneWidget);
  });

  testWidgets('going to the background pauses; Try again goes on (NF-13)', (
    tester,
  ) async {
    await pumpCheck(tester);
    await startCheck(tester);
    await capture(tester, (t) => sideView(t));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpAndSettle();
    expect(source.running, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(source.running, isTrue);
    expect(find.textContaining('Paused'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('posture_try_again')));
    await tester.pump();
    for (var i = 0; i < 2; i++) {
      await capture(tester, (t) => sideView(t));
    }
    expect(find.text('Head angle 52°.'), findsOneWidget);
    expect((await store.postureChecks()).single.captures, 3);
  });

  test('result wording helpers', () {
    expect(headAngleText(51.6), 'Head angle 52°');
    expect(shoulderPositionText(-0.031), '0.03 torso lengths behind the hip');
    expect(earlierHeadAnglesText(const []), isNull);
  });
}
