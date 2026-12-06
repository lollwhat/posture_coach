import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_theme.dart';
import '../../platform/pose/live_pose_source.dart';
import '../coaching/pose_spike/skeleton_painter.dart';
import 'recording_controller.dart';

/// Recording mode (D10): records raw landmark fixtures (D11) following a
/// script. Only reachable in builds made with `RECORDING_MODE=true`.
class RecordingScreen extends StatefulWidget {
  const RecordingScreen({super.key});

  @override
  State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen>
    with WidgetsBindingObserver {
  final _controller = RecordingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // FrameGeometry assumes a portrait-up UI.
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    _controller.init(rootBundle);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive || AppLifecycleState.paused:
        _controller.stop(interrupted: true);
        _controller.pauseCamera();
      case AppLifecycleState.resumed:
        _controller.startCamera();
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
    final colors = CoachColors.of(context);
    return Scaffold(
      backgroundColor: colors.camera,
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final c = _controller;
          final recording = c.phase == RecordingPhase.recording;
          return Stack(
            fit: StackFit.expand,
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
                    : c.buildPreview(
                        overlay: CustomPaint(
                          painter: SkeletonPainter(
                            c.latestFrame,
                            mirrorDisplay: c.previewMirrored,
                            palette: colors.dev.skeleton,
                          ),
                        ),
                      ),
              ),
              // While recording, a tap anywhere is a rep marker.
              if (recording)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => c.mark(),
                ),
              if (recording || c.phase == RecordingPhase.countdown)
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: recording
                            ? colors.dev.recording
                            : colors.dev.recordingIdle,
                        width: 8,
                      ),
                    ),
                  ),
                ),
              SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StatusBar(controller: c),
                    const Spacer(),
                    if (c.phase == RecordingPhase.countdown)
                      Text(
                        '${c.countdownLeft}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.dev.recordingIdle,
                          fontSize: 160,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    const Spacer(),
                    switch (c.phase) {
                      RecordingPhase.idle => _SetupPanel(controller: c),
                      RecordingPhase.countdown => _StopButton(
                        label: 'Cancel',
                        onStop: c.stop,
                      ),
                      RecordingPhase.recording => _RecordingPanel(
                        controller: c,
                      ),
                      RecordingPhase.review => _ReviewPanel(controller: c),
                    },
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Always-visible banner: this is the recording build, and whether
/// landmarks are being recorded right now (D10).
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.controller});

  final RecordingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final recording = c.phase == RecordingPhase.recording;
    String mmss(Duration d) =>
        '${d.inMinutes.toString().padLeft(2, '0')}:'
        '${(d.inSeconds % 60).toString().padLeft(2, '0')}';
    final dev = CoachColors.of(context).dev;
    // White on the old orange was 2.2:1; dark text on it passes.
    final fg = recording ? dev.onRecording : dev.onRecordingIdle;
    return Container(
      color: recording ? dev.recording : dev.recordingIdleStrong,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Icon(
            recording ? Icons.fiber_manual_record : Icons.science,
            color: fg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              recording
                  ? 'RECORDING LANDMARKS  ${mmss(c.elapsed)} / '
                        '${mmss(Duration(seconds: c.lengthSeconds))}'
                  : 'Recording mode build (testing only)',
              style: TextStyle(color: fg, fontWeight: FontWeight.bold),
            ),
          ),
          if (!recording)
            Text('saved: ${c.savedCount}', style: TextStyle(color: fg)),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.all(8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: CoachColors.of(context).camera.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(12),
    ),
    child: DefaultTextStyle(
      style: TextStyle(color: CoachColors.of(context).onCamera),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

class _SetupPanel extends StatelessWidget {
  const _SetupPanel({required this.controller});

  final RecordingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final script = c.script;
    final colors = CoachColors.of(context);
    return _Panel(
      children: [
        if (c.lastSaved case final saved?)
          Text('Saved $saved', style: TextStyle(color: colors.dev.recordingOk)),
        DropdownButton<RecordingScript>(
          value: script,
          isExpanded: true,
          dropdownColor: colors.dev.panelDark,
          style: TextStyle(color: colors.onCamera),
          hint: Text('No scripts', style: TextStyle(color: colors.onCamera)),
          items: [
            for (final s in c.scripts)
              DropdownMenuItem(value: s, child: Text(s.title)),
          ],
          onChanged: (s) => c.configure(script: s),
        ),
        if (script != null) _ScriptDetails(script: script),
        const SizedBox(height: 8),
        _Choices(
          label: 'Countdown',
          values: RecordingController.countdownChoices,
          selected: c.countdownSeconds,
          onSelected: (v) => c.configure(countdown: v),
        ),
        _Choices(
          label: 'Stop after',
          values: RecordingController.lengthChoices,
          selected: c.lengthSeconds,
          onSelected: (v) => c.configure(length: v),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: c.switchCamera,
              icon: const Icon(Icons.cameraswitch),
              label: Text(
                c.facing == CameraFacing.front ? 'Front cam' : 'Rear cam',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: colors.dev.recording,
                  foregroundColor: colors.dev.onRecording,
                ),
                onPressed: script == null ? null : c.arm,
                icon: const Icon(Icons.fiber_manual_record),
                label: const Text('Start countdown'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ScriptDetails extends StatelessWidget {
  const _ScriptDetails({required this.script});

  final RecordingScript script;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxHeight: 180),
    child: SingleChildScrollView(
      child: Text(
        [
          script.setup,
          for (final s in script.segments)
            '• ${s.reps} × ${s.fault ?? 'good'}: ${s.instruction}',
          'Expected reps: ${script.expectedRepCount}. Do every rep before '
              'the auto-stop. A helper taps the screen once per rep; '
              'with no helper, leave markers empty rather than walking '
              'to the phone.',
        ].join('\n'),
        style: const TextStyle(fontSize: 13),
      ),
    ),
  );
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.label,
    required this.values,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<int> values;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 84, child: Text(label)),
      Expanded(
        child: Wrap(
          spacing: 6,
          children: [
            for (final v in values)
              ChoiceChip(
                label: Text('${v}s'),
                selected: v == selected,
                onSelected: (_) => onSelected(v),
              ),
          ],
        ),
      ),
    ],
  );
}

class _RecordingPanel extends StatelessWidget {
  const _RecordingPanel({required this.controller});

  final RecordingController controller;

  @override
  Widget build(BuildContext context) {
    final r = controller.recorder;
    final expected = controller.script?.expectedRepCount ?? 0;
    final colors = CoachColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Tap anywhere for each rep: ${r?.markers.length ?? 0} / $expected',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.onCamera,
            fontSize: 22,
            fontWeight: FontWeight.bold,
            shadows: const [Shadow(blurRadius: 4)],
          ),
        ),
        _StopButton(label: 'Hold to stop', onStop: controller.stop),
      ],
    );
  }
}

/// Stops on a long press, so marker taps cannot end a recording by mistake.
class _StopButton extends StatelessWidget {
  const _StopButton({required this.label, required this.onStop});

  final String label;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Center(
      child: GestureDetector(
        onLongPress: onStop,
        child: Chip(
          avatar: Icon(Icons.stop, color: CoachColors.of(context).onCamera),
          label: Text(label),
          backgroundColor: CoachColors.of(context).dev.panel,
          labelStyle: TextStyle(color: CoachColors.of(context).onCamera),
        ),
      ),
    ),
  );
}

class _ReviewPanel extends StatefulWidget {
  const _ReviewPanel({required this.controller});

  final RecordingController controller;

  @override
  State<_ReviewPanel> createState() => _ReviewPanelState();
}

class _ReviewPanelState extends State<_ReviewPanel> {
  final _subject = TextEditingController(text: 'developer');
  final _notes = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _subject.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.save(
        subject: _subject.text.trim(),
        notes: _notes.text,
      );
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final r = c.recorder!;
    final frames = r.frames.length;
    final posePct = frames == 0 ? 0 : (r.framesWithPose * 100 / frames).round();
    final expected = c.script?.expectedRepCount ?? 0;
    final colors = CoachColors.of(context);
    final fieldStyle = TextStyle(color: colors.onCamera);
    final labelStyle = TextStyle(color: colors.onCameraMuted);
    return _Panel(
      children: [
        Text(
          'Recorded ${(c.elapsed.inMilliseconds / 1000).toStringAsFixed(1)} s, '
          '$frames frames, pose in $posePct %, '
          '${r.markers.length} markers (script: $expected reps)'
          '${c.interrupted ? '\nStopped early: app went to the background.' : ''}',
        ),
        if (c.elapsed < const Duration(seconds: 30))
          Text(
            'Shorter than 30 s: fixtures should be at least 30 s.',
            style: TextStyle(color: colors.dev.recordingIdle),
          ),
        TextField(
          controller: _subject,
          style: fieldStyle,
          decoration: InputDecoration(
            labelText: 'Subject (developer or code like P01, never a name)',
            labelStyle: labelStyle,
          ),
        ),
        TextField(
          controller: _notes,
          style: fieldStyle,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: 'Notes: light, distance, anything off-script',
            labelStyle: labelStyle,
          ),
        ),
        if (_error case final e?)
          Text(e, style: TextStyle(color: colors.dev.recordingIdle)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _saving ? null : c.discard,
                child: const Text('Discard'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Save fixture'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
