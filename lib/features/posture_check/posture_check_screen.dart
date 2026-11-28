import 'package:coach_core/coach_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../coaching/camera_privacy_note.dart';
import '../coaching/pose_spike/skeleton_painter.dart';
import 'posture_check_controller.dart';

/// "Head angle 52°".
String headAngleText(double degrees) => 'Head angle ${degrees.round()}°';

/// "0.08 torso lengths ahead of the hip", "0.03 torso lengths behind the
/// hip".
String shoulderPositionText(double torsoLengths) {
  final where = torsoLengths < 0 ? 'behind' : 'ahead of';
  return '${torsoLengths.abs().toStringAsFixed(2)} torso lengths $where the '
      'hip';
}

/// "Your earlier checks: 53°, 51°" (newest first, at most [max]), or null
/// for the first check on that side.
String? earlierHeadAnglesText(List<SavedPostureCheck> earlier, {int max = 5}) {
  final values = [
    for (final c in earlier.take(max))
      if (c[PostureMeasure.headAngle] case final v?) '${v.round()}°',
  ];
  if (values.isEmpty) return null;
  return 'Your earlier checks: ${values.join(', ')}';
}

/// As [earlierHeadAnglesText], for shoulder position.
String? earlierShouldersText(List<SavedPostureCheck> earlier, {int max = 5}) {
  final values = [
    for (final c in earlier.take(max))
      if (c[PostureMeasure.shoulderAheadOfHip] case final v?)
        v.toStringAsFixed(2),
  ];
  if (values.isEmpty) return null;
  return 'Shoulder position in your earlier checks: ${values.join(', ')}';
}

/// The posture check flow (HE-5, D31).
class PostureCheckScreen extends ConsumerStatefulWidget {
  const PostureCheckScreen({super.key, required this.onDone});

  /// Leaves the check (back to the programme).
  final VoidCallback onDone;

  @override
  ConsumerState<PostureCheckScreen> createState() => _PostureCheckScreenState();
}

class _PostureCheckScreenState extends ConsumerState<PostureCheckScreen>
    with WidgetsBindingObserver {
  PostureCheckController get _controller =>
      ref.read(postureCheckControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive || AppLifecycleState.paused:
        _controller.onInterrupted();
      case AppLifecycleState.resumed:
        _controller.onResumed();
      default:
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations([]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(postureCheckControllerProvider);
    final content = ref.watch(postureCheckContentProvider);
    if (content case AsyncError(:final error)) {
      return _Message('The posture check could not be loaded: $error');
    }
    final c = content.value;
    if (c == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (state.error case final e?) return _Message(e);
    return switch (state.step) {
      PostureCheckStep.cameraPrivacy => CameraPrivacyNote(
        title: 'Posture check',
        purpose:
            'During a posture check the app uses the front camera to measure '
            'your head and shoulder position.',
        startsWhen: 'the check starts',
        onContinue: _controller.acknowledgeCameraPrivacy,
      ),
      PostureCheckStep.setup => _SetupStep(
        content: c,
        side: state.nearSide,
        onSide: _controller.setNearSide,
        onStart: _controller.start,
      ),
      PostureCheckStep.live when state.cameraDenied => _Message(
        defaultTargetPlatform == TargetPlatform.iOS
            ? 'Camera access is off. Open the Settings app, tap Posture '
                  'Coach and turn on Camera, then come back here and tap '
                  'Try again.'
            : 'Camera access is off. Open the Settings app, tap Apps, then '
                  'Posture Coach, then Permissions, and allow Camera. Then '
                  'come back here and tap Try again.',
        action: ('Try again', _controller.retryCamera),
      ),
      PostureCheckStep.live => _LiveStep(state: state, controller: _controller),
      PostureCheckStep.result => _ResultStep(
        state: state,
        content: c,
        onDone: widget.onDone,
      ),
    };
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action});

  final String text;
  final (String, VoidCallback)? action;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Posture check')),
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: Theme.of(context).textTheme.bodyLarge),
          const Spacer(),
          if (action case (final label, final onPressed))
            FilledButton(onPressed: onPressed, child: Text(label)),
        ],
      ),
    ),
  );
}

class _SetupStep extends StatelessWidget {
  const _SetupStep({
    required this.content,
    required this.side,
    required this.onSide,
    required this.onStart,
  });

  final PostureCheckContent content;
  final Side side;
  final ValueChanged<Side> onSide;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Posture check')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Set up', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 12),
              Text('Side towards the phone', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              SegmentedButton<Side>(
                key: const ValueKey('posture_side'),
                segments: const [
                  ButtonSegment(value: Side.left, label: Text('Left')),
                  ButtonSegment(value: Side.right, label: Text('Right')),
                ],
                selected: {side},
                onSelectionChanged: (s) => onSide(s.single),
              ),
              const Divider(height: 24),
              Expanded(
                child: ListView(
                  children: [
                    for (final (i, step) in content.stepsFor(side.name).indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          '${i + 1}. $step',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      'Nothing from the camera is saved or sent. Only the '
                      'measured values are kept on this phone.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              FilledButton(
                key: const ValueKey('posture_start'),
                onPressed: onStart,
                child: const Text('Start the check'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveStep extends StatelessWidget {
  const _LiveStep({required this.state, required this.controller});

  final PostureCheckState state;
  final PostureCheckController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final capture = state.capturesDone + 1;
    final status = switch (state.stage) {
      PostureLiveStage.countdown =>
        'Capture $capture of ${PostureCheckController.captureCount}: '
            'measuring in ${state.secondsLeft} s',
      PostureLiveStage.capturing =>
        'Capture $capture of ${PostureCheckController.captureCount}: '
            'hold still',
      PostureLiveStage.paused => switch (state.retake) {
        final r? => retakeText(r, state.nearSide),
        null => 'Paused. Tap Try again when you are back in place.',
      },
    };
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('Posture check')),
      body: Stack(
        children: [
          Center(
            child: controller.buildPreview(
              overlay: CustomPaint(
                painter: SkeletonPainter(
                  controller.latestFrame,
                  mirrorDisplay: controller.previewMirrored,
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      status,
                      key: const ValueKey('posture_status'),
                      style: theme.textTheme.titleMedium,
                    ),
                    if (state.stage == PostureLiveStage.paused) ...[
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const ValueKey('posture_try_again'),
                        onPressed: controller.tryAgain,
                        child: const Text('Try again'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultStep extends ConsumerWidget {
  const _ResultStep({
    required this.state,
    required this.content,
    required this.onDone,
  });

  final PostureCheckState state;
  final PostureCheckContent content;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final result = state.result!;
    final all = ref.watch(postureChecksProvider).value ?? const [];
    final earlier = earlierChecks(all, result);
    final head = result[PostureMeasure.headAngle]!;
    final shoulder = result[PostureMeasure.shoulderAheadOfHip]!;
    final headEarlier = earlierHeadAnglesText(earlier);
    final shoulderEarlier = earlierShouldersText(earlier);
    final sameSide = [...earlier.reversed, result];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Posture check'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${headAngleText(head)}.',
              key: const ValueKey('posture_head'),
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Shoulder position: ${shoulderPositionText(shoulder)}.',
              key: const ValueKey('posture_shoulder'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              '${_cap(result.nearSide.name)} side towards the phone, '
              '${result.captures} captures averaged.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (headEarlier == null)
              Text(
                'This is your first posture check with your '
                '${result.nearSide.name} side towards the phone.',
                key: const ValueKey('posture_first'),
                style: theme.textTheme.bodyLarge,
              )
            else ...[
              Text(
                headEarlier,
                key: const ValueKey('posture_earlier'),
                style: theme.textTheme.bodyLarge,
              ),
              if (shoulderEarlier != null)
                Text(shoulderEarlier, style: theme.textTheme.bodyLarge),
              if (!content.trendEnabled)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Small differences between checks may be measurement '
                    'noise.',
                    key: const ValueKey('posture_noise_snapshot'),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
            ],
            // D31: a trend only once the multi-day run (O6) passes.
            if (content.trendEnabled && sameSide.length >= 2) ...[
              const SizedBox(height: 16),
              Text(
                'Head angle in your checks',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              SizedBox(
                key: const ValueKey('posture_trend'),
                height: 160,
                child: CustomPaint(
                  painter: PostureTrendPainter([
                    for (final c in sameSide) c[PostureMeasure.headAngle]!,
                  ], color: theme.colorScheme.primary),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Head angle changes smaller than '
                '${content.trendNoiseDegrees!.toStringAsFixed(1)}° may be '
                'measurement noise.',
                key: const ValueKey('posture_noise'),
                style: theme.textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 16),
            Text(
              content.explanation,
              key: const ValueKey('posture_explanation'),
              style: theme.textTheme.bodyMedium,
            ),
            if (state.saveFailed) ...[
              const SizedBox(height: 12),
              const Text(
                "This check couldn't be saved to your history.",
                key: ValueKey('posture_save_failed'),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const ValueKey('posture_done'),
              onPressed: onDone,
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

String _cap(String s) => s[0].toUpperCase() + s.substring(1);

/// A plain line through [values], oldest to newest, scaled to their own
/// range. No reference line, band or label: only the user's own checks.
class PostureTrendPainter extends CustomPainter {
  PostureTrendPainter(this.values, {required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    var lo = values.reduce((a, b) => a < b ? a : b);
    var hi = values.reduce((a, b) => a > b ? a : b);
    if (hi - lo < 1) {
      final mid = (hi + lo) / 2;
      lo = mid - 0.5;
      hi = mid + 0.5;
    }
    Offset at(int i) => Offset(
      8 + (size.width - 16) * i / (values.length - 1),
      8 + (size.height - 16) * (1 - (values[i] - lo) / (hi - lo)),
    );
    final line = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(path, line);
    final dot = Paint()..color = color;
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(at(i), 3, dot);
    }
  }

  @override
  bool shouldRepaint(PostureTrendPainter old) =>
      old.color != color || !_same(old.values, values);

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
