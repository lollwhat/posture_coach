import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_theme.dart';
import '../../../platform/pose/live_pose_source.dart';
import '../coaching_debug_entry.dart';
import '../skeleton_painter.dart';
import 'pose_spike_controller.dart';
import 'spike_setup.dart';

/// Increment 1 pose spike: live preview with skeleton overlay, camera
/// toggle, live fps / likelihood readout and aggregate measurement sessions.
class PoseSpikeScreen extends StatefulWidget {
  const PoseSpikeScreen({super.key});

  @override
  State<PoseSpikeScreen> createState() => _PoseSpikeScreenState();
}

class _PoseSpikeScreenState extends State<PoseSpikeScreen>
    with WidgetsBindingObserver {
  final _controller = PoseSpikeController();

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
        if (_controller.measuring) _controller.stopMeasuring();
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

  void _toggleMeasuring() {
    if (!_controller.measuring) {
      _controller.startMeasuring();
      return;
    }
    final report = _controller.stopMeasuring();
    if (report == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: SelectableText(
            report,
            style: const TextStyle(fontFamily: 'Courier', fontSize: 12),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    return Scaffold(
      backgroundColor: colors.camera,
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
                          style: TextStyle(color: colors.onCamera),
                        ),
                      )
                    : LivePreview(controller: c),
              ),
              SafeArea(child: _Readout(controller: c)),
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  child: _Controls(
                    controller: c,
                    onToggleMeasuring: _toggleMeasuring,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class LivePreview extends StatelessWidget {
  const LivePreview({super.key, required this.controller});

  final PoseSpikeController controller;

  @override
  Widget build(BuildContext context) => controller.buildPreview(
    overlay: CustomPaint(
      painter: SkeletonPainter(
        controller.latestFrame,
        mirrorDisplay: controller.previewMirrored,
        palette: CoachColors.of(context).dev.skeleton,
      ),
    ),
  );
}

class _Readout extends StatelessWidget {
  const _Readout({required this.controller});

  final PoseSpikeController controller;

  @override
  Widget build(BuildContext context) {
    final live = controller.live;
    String f(double? v) => v == null ? '-' : v.toStringAsFixed(1);
    String ms(Duration? d) =>
        d == null ? '-' : '${(d.inMicroseconds / 1000).round()}';
    final dropPct = (live == null || live.deliveredFrames == 0)
        ? '-'
        : '${(live.droppedFrames * 100 / live.deliveredFrames).round()}%';
    final colors = CoachColors.of(context);
    final style = TextStyle(
      color: colors.onCamera,
      fontSize: 12,
      fontFamily: 'Courier',
    );
    return Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(8),
      color: colors.camera.withValues(alpha: 0.54),
      child: ValueListenableBuilder<PoseFrame?>(
        valueListenable: controller.latestFrame,
        builder: (context, frame, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'proc ${live?.processedFrames ?? '-'} fps  '
              'cam ${f(live?.cameraFps)}  drop $dropPct  '
              'lat ${ms(live?.latencyP50)}/${ms(live?.latencyMax)} ms',
              style: style,
            ),
            Text(
              '${controller.facing.name} ${controller.resolution.name}  '
              'img ${frame == null ? '-' : '${frame.imageWidth}x${frame.imageHeight}'}'
              '${frame == null ? '  NO POSE' : ''}',
              style: style,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 10,
              children: [
                for (final joint in controller.setup.requiredJoints)
                  Text(
                    '${joint.name} '
                    '${frame?.landmarks[joint]?.likelihood.toStringAsFixed(2) ?? '--'}',
                    style: style.copyWith(
                      color: sideColor(joint, colors.dev.skeleton),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.controller, required this.onToggleMeasuring});

  final PoseSpikeController controller;
  final VoidCallback onToggleMeasuring;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final locked = c.measuring;
    final colors = CoachColors.of(context);
    return Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(8),
      color: colors.camera.withValues(alpha: 0.54),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final s in SpikeSetup.values)
                ChoiceChip(
                  label: Text(s.label),
                  selected: c.setup == s,
                  onSelected: locked ? null : (_) => c.setSetup(s),
                ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton.filledTonal(
                tooltip: 'Copy reports',
                onPressed: c.reports.isEmpty
                    ? null
                    : () => _copyReports(context, c.reports),
                icon: Badge.count(
                  count: c.reports.length,
                  isLabelVisible: c.reports.isNotEmpty,
                  child: const Icon(Icons.copy_all),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Coaching',
                onPressed: locked ? null : () => _openCoaching(context, c),
                icon: const Icon(Icons.fitness_center),
              ),
              IconButton.filledTonal(
                tooltip: 'Switch camera',
                onPressed: locked ? null : c.switchCamera,
                icon: const Icon(Icons.cameraswitch),
              ),
              SegmentedButton<CaptureResolution>(
                segments: [
                  for (final r in CaptureResolution.values)
                    ButtonSegment(value: r, label: Text(r.name)),
                ],
                selected: {c.resolution},
                onSelectionChanged: locked
                    ? null
                    : (s) => c.setResolution(s.single),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: locked ? colors.dev.recording : null,
                  foregroundColor: locked ? colors.dev.onRecording : null,
                ),
                onPressed: onToggleMeasuring,
                child: Text(locked ? 'Stop ${c.measuredSeconds}s' : 'Measure'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _copyReports(BuildContext context, List<String> reports) async {
  // Aggregate metrics only; goes to the local clipboard, never the network.
  await Clipboard.setData(ClipboardData(text: reports.join('\n\n')));
  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text('Copied ${reports.length} report(s)')));
}

/// Opens the coaching dev entry with the spike's camera off, since only one
/// camera session can run at a time.
Future<void> _openCoaching(
  BuildContext context,
  PoseSpikeController controller,
) async {
  controller.suspended = true;
  try {
    await controller.pause();
    if (context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const CoachingDebugEntry()),
      );
    }
  } finally {
    controller.suspended = false;
    // The coaching screen unlocks orientation when it closes; this screen
    // needs portrait (FrameGeometry).
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await controller.start();
  }
}
