import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../platform/pose/live_pose_source.dart';
import '../../platform/pose/pose_source.dart';
import '../../platform/speech/speaker.dart';
import '../coaching/pose_spike/skeleton_painter.dart';
import 'posture_spike_controller.dart';

/// Developer screen for the posture check repeatability spike (D31). Prop
/// the phone upright, stand side-on about 2.5 m away, and tap Measure: a
/// spoken countdown, a 3-second capture, then the head angle read aloud.
class PostureSpikeScreen extends StatefulWidget {
  const PostureSpikeScreen({super.key, this.source, this.speaker});

  /// Defaults to the camera and the device's text to speech.
  final PoseSource? source;
  final Speaker? speaker;

  @override
  State<PostureSpikeScreen> createState() => _PostureSpikeScreenState();
}

class _PostureSpikeScreenState extends State<PostureSpikeScreen>
    with WidgetsBindingObserver {
  late final _controller = PostureSpikeController(
    source: widget.source ?? LivePoseSource(),
    speaker: widget.speaker ?? TtsSpeaker(),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // FrameGeometry assumes a portrait-up UI.
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _controller.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive || AppLifecycleState.paused:
        _controller.pause();
      case AppLifecycleState.resumed:
        _controller.start();
      default:
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations([]);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final c = _controller;
          return Stack(
            children: [
              Center(
                child: c.error != null
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          c.error!,
                          style: const TextStyle(color: Colors.white),
                        ),
                      )
                    : c.buildPreview(
                        overlay: CustomPaint(
                          painter: SkeletonPainter(
                            c.latestFrame,
                            mirrorDisplay: c.previewMirrored,
                          ),
                        ),
                      ),
              ),
              SafeArea(child: _Readout(controller: c)),
              if (c.busy) Center(child: _StageBadge(controller: c)),
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(child: _Controls(controller: c)),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout({required this.controller});

  final PostureSpikeController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    String n(double? v, int digits) =>
        v == null ? '-' : v.toStringAsFixed(digits);
    const style = TextStyle(
      color: Colors.white,
      fontSize: 13,
      fontFamily: 'Courier',
    );
    return Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(8),
      color: Colors.black54,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'head angle ${n(c.liveHeadAngle, 1)} deg   '
            'shoulder ahead ${n(c.liveShoulderAheadOfHip, 3)}',
            style: style,
          ),
          Text(
            c.liveIssue == null
                ? 'measurable'
                : 'not measurable: ${c.liveIssue!.name}',
            style: style.copyWith(
              color: c.liveIssue == null ? Colors.greenAccent : Colors.amber,
            ),
          ),
          Text(
            'trials ${c.trials.length}   checks ${c.checks.length}   '
            'near side ${c.nearSide.name}',
            style: style,
          ),
          for (final p in PhonePlacement.values)
            Text(
              '${p.name}: ${_summaryLine(c.headSummary(p, c.nearSide))}',
              style: style,
            ),
        ],
      ),
    );
  }

  static String _summaryLine(RepeatabilitySummary? s) => s == null
      ? 'need 2 usable trials'
      : 'n ${s.n} sd ${s.sd.toStringAsFixed(1)} '
            'MDC95 ${s.mdc95.toStringAsFixed(1)} deg';
}

class _StageBadge extends StatelessWidget {
  const _StageBadge({required this.controller});

  final PostureSpikeController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final capturing = c.stage == PostureSpikeStage.capturing;
    final progress = c.checkRunning
        ? 'Capture ${c.checkCapturesDone + 1} of '
              '${PostureSpikeController.checkCaptures}\n'
        : '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      color: Colors.black54,
      child: Text(
        '$progress${capturing ? 'Hold still' : '${c.secondsLeft}'}',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white, fontSize: 48),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.controller});

  final PostureSpikeController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final locked = c.busy;
    return Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(8),
      color: Colors.black54,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Single capture')),
              ButtonSegment(
                value: true,
                label: Text(
                  '${PostureSpikeController.checkCaptures}-capture check',
                ),
              ),
            ],
            selected: {c.checkMode},
            onSelectionChanged: locked ? null : (s) => c.setCheckMode(s.single),
          ),
          SegmentedButton<PhonePlacement>(
            segments: [
              for (final p in PhonePlacement.values)
                ButtonSegment(value: p, label: Text(p.label)),
            ],
            selected: {c.placement},
            onSelectionChanged: locked ? null : (s) => c.setPlacement(s.single),
          ),
          SegmentedButton<Side>(
            segments: const [
              ButtonSegment(value: Side.left, label: Text('Left side near')),
              ButtonSegment(value: Side.right, label: Text('Right side near')),
            ],
            selected: {c.nearSide},
            onSelectionChanged: locked ? null : (s) => c.setNearSide(s.single),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton.filledTonal(
                tooltip: 'Copy report',
                onPressed: () => _copyReport(context, c.report()),
                icon: const Icon(Icons.copy_all),
              ),
              IconButton.filledTonal(
                tooltip: 'Delete last trial',
                onPressed: locked || c.trials.isEmpty
                    ? null
                    : c.deleteLastTrial,
                icon: const Icon(Icons.undo),
              ),
              FilledButton(
                key: const Key('measure'),
                style: FilledButton.styleFrom(
                  backgroundColor: locked ? Colors.red : null,
                ),
                onPressed: locked ? c.cancelTrial : c.startTrial,
                child: Text(locked ? 'Cancel' : 'Measure'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _copyReport(BuildContext context, String report) async {
  // Per-capture summaries only, no frames or landmarks (NF-4). The app
  // makes no network call; the system clipboard may sync to the
  // developer's own devices.
  await Clipboard.setData(ClipboardData(text: report));
  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(const SnackBar(content: Text('Report copied')));
}
