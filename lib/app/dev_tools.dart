import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/coaching/coaching_providers.dart';
import '../features/coaching/pose_spike/pose_spike_screen.dart';
import '../features/recording/recording_screen.dart';
import '../features/recording/timing_log_file.dart';
import '../features/home/home_content.dart';
import '../features/routines/run_sample.dart';
import 'build_flags.dart';
import 'routes.dart';
import 'theme/app_theme.dart';
import 'widgets/widget_gallery.dart';

/// Whether the developer screens exist in this build: debug builds, and
/// builds made with the recording flag (which run in profile mode, D10).
final devToolsEnabledProvider = Provider<bool>(
  (ref) => kDebugMode || kRecordingMode,
);

/// The O2 timing log sink (NF-1, NF-2) for `lib/main.dart`: a file writer
/// in recording builds, `null` otherwise. [kTimingLogEnabled] is
/// a compile-time constant, so a normal build compiles the writer out and
/// has no timing log path (NF-4).
TimingLogSink? devTimingLogSink() => kTimingLogEnabled ? TimingLogFile() : null;

/// App-bar button that opens the developer screens. Renders nothing in a
/// normal release build.
class DevToolsButton extends ConsumerWidget {
  const DevToolsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(devToolsEnabledProvider)) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Developer tools',
      icon: const Icon(Icons.bug_report_outlined),
      onPressed: () => context.push(Routes.dev),
    );
  }
}

/// Developer screens: the Increment 1 pose spike, the U1 widget gallery, a
/// sample routine run (R3's iPhone check until R4) and, in recording
/// builds, fixture recording.
class DevHomeScreen extends StatelessWidget {
  const DevHomeScreen({super.key});

  /// Opens the sample routine, if the content is loaded. Reads the content
  /// only when tapped, so the screen builds without a provider scope.
  void _openSample(BuildContext context) {
    final container = ProviderScope.containerOf(context, listen: false);
    final sample = sampleRoutineRun(
      container.read(homeContentGateProvider).value,
    );
    if (sample != null) context.push(Routes.run, extra: sample);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Formly (dev)')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PoseSpikeScreen(),
                ),
              ),
              child: const Text('Pose spike'),
            ),
            FilledButton(
              key: const ValueKey('dev_widget_gallery'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WidgetGalleryScreen(),
                ),
              ),
              child: const Text('Widget gallery'),
            ),
            FilledButton(
              key: const ValueKey('dev_sample_routine'),
              onPressed: () => _openSample(context),
              child: const Text('Sample routine (3 exercises)'),
            ),
            // Compile-time constant: absent from normal builds (D10, NF-4).
            if (kRecordingMode)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: CoachColors.of(context).dev.recording,
                  foregroundColor: CoachColors.of(context).dev.onRecording,
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const RecordingScreen(),
                  ),
                ),
                icon: const Icon(Icons.fiber_manual_record),
                label: const Text('Record fixture'),
              ),
          ],
        ),
      ),
    );
  }
}
