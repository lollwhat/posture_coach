import '../timing/timing_log.dart';
import 'statistics.dart';

/// Nearest-rank percentile ([p] in 0–1) of [values]; `null` when empty.
double? percentile(Iterable<double> values, double p) {
  final s = values.toList()..sort();
  if (s.isEmpty) return null;
  final rank = (p * s.length).ceil().clamp(1, s.length);
  return s[rank - 1];
}

/// Median, 90th percentile and max of a set of delays, in milliseconds.
final class DelayStats {
  DelayStats(Iterable<double> ms) : values = List.unmodifiable(ms);

  final List<double> values;
  int get n => values.length;
  double? get median => _median(values);
  double? get p90 => percentile(values, 0.9);
  double? get max =>
      values.isEmpty ? null : values.reduce((a, b) => a > b ? a : b);
}

double? _median(Iterable<double> v) => median(v);

/// Processed frame rate in one 10-second window of a log.
final class FpsWindow {
  const FpsWindow({
    required this.startSecond,
    required this.seconds,
    required this.processed,
    required this.dropped,
    required this.coaching,
    required this.full,
  });

  final int startSecond;

  /// Whole seconds of the window that had frames (10 for a full window).
  final int seconds;
  final int processed;
  final int dropped;

  /// Every second of the window was in the coaching stage (after the
  /// framing check passed). NF-1 is measured during coaching only.
  final bool coaching;

  double get fps => seconds == 0 ? 0 : processed / seconds;

  /// A window counts for min and median only when all 10 seconds had
  /// frames, all were coaching, and it does not hold the log's last
  /// (partial) second.
  final bool full;
}

/// The O2 summary of one or more timing logs.
final class TimingSummary {
  TimingSummary(this.logs);

  final List<TimingLog> logs;

  static const windowSeconds = 10;

  Iterable<SpeechTiming> _speech(SpeechKind kind) =>
      logs.expand((l) => l.speech).where((s) => s.kind == kind);

  /// Frame received → speech started (includes the detector), in ms.
  /// Utterances with a negative delay are left out ([negative]).
  DelayStats captureToStart(SpeechKind kind) => DelayStats([
    for (final s in _speech(kind))
      if (s.captureToStart case final d? when !_isNegative(s))
        d.inMicroseconds / 1000,
  ]);

  /// Rep decided → speech started, in ms. Negative delays left out.
  DelayStats decisionToStart(SpeechKind kind) => DelayStats([
    for (final s in _speech(kind))
      if (s.decisionToStart case final d? when !_isNegative(s))
        d.inMicroseconds / 1000,
  ]);

  static bool _isNegative(SpeechTiming s) =>
      s.decisionToStart != null && s.decisionToStart! < Duration.zero;

  /// Utterances whose engine start came before the rep was decided: the
  /// start report of an earlier utterance credited to this one (they share
  /// one engine callback). Counted, never averaged in.
  int negative(SpeechKind kind) => _speech(kind).where(_isNegative).length;

  /// Utterances the engine never reported starting.
  int neverStarted(SpeechKind kind) =>
      _speech(kind).where((s) => s.startedAt == null).length;

  static List<FpsWindow> windows(TimingLog log) {
    final bySecond = {for (final s in log.seconds) s.second: s};
    if (bySecond.isEmpty) return const [];
    final last = log.seconds.last.second;
    final out = <FpsWindow>[];
    for (var start = 0; start <= last; start += windowSeconds) {
      final inWindow = [
        for (var s = start; s < start + windowSeconds; s++) ?bySecond[s],
      ];
      if (inWindow.isEmpty) continue;
      out.add(
        FpsWindow(
          startSecond: start,
          seconds: inWindow.length,
          processed: inWindow.fold(0, (a, s) => a + s.processed),
          dropped: inWindow.fold(0, (a, s) => a + s.dropped),
          coaching: inWindow.every((s) => s.coaching),
          full:
              inWindow.length == windowSeconds &&
              start + windowSeconds - 1 < last &&
              inWindow.every((s) => s.coaching),
        ),
      );
    }
    return out;
  }

  String toMarkdown() {
    final b = StringBuffer();
    String f(double? v) => v == null ? '-' : v.toStringAsFixed(0);
    final builds = {for (final l in logs) l.buildMode};
    b
      ..writeln('# O2 timing summary')
      ..writeln()
      ..writeln(
        'Logs: ${logs.length}. Build modes: ${builds.join(', ')}. '
        'Devices: ${{for (final l in logs) l.device ?? 'unknown'}.join('; ')}.',
      );
    if (builds.any((m) => m != 'profile')) {
      b.writeln(
        '\n**Warning:** not every log is from a profile build; debug '
        'timings are not valid for O2.',
      );
    }
    b
      ..writeln()
      ..writeln('## Speech delay (NF-2, target ≤ 500 ms, provisional)')
      ..writeln()
      ..writeln(
        '| Speech | Measured from | n | Median ms | P90 ms | Max ms | '
        'Never started | Negative (left out) |',
      )
      ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- |');
    for (final kind in SpeechKind.values) {
      for (final (label, stats) in [
        ('frame received', captureToStart(kind)),
        ('rep decided', decisionToStart(kind)),
      ]) {
        b.writeln(
          '| ${kind.name} | $label | ${stats.n} | ${f(stats.median)} | '
          '${f(stats.p90)} | ${f(stats.max)} | ${neverStarted(kind)} | '
          '${negative(kind)} |',
        );
      }
    }
    b
      ..writeln()
      ..writeln('## Camera start')
      ..writeln()
      ..writeln('| Log | Trigger | To first frame ms | To first pose ms |')
      ..writeln('| --- | --- | --- | --- |');
    for (final l in logs) {
      for (final c in l.cameraStarts) {
        double? since(Duration? t) =>
            t == null ? null : (t - c.requestedAt).inMicroseconds / 1000;
        b.writeln(
          '| ${_name(l)} | ${c.trigger} | ${f(since(c.firstFrameAt))} | '
          '${f(since(c.firstPoseAt))} |',
        );
      }
    }
    b
      ..writeln()
      ..writeln(
        '## Frame rate per $windowSeconds s (NF-1, target ≥ 20 fps, '
        'provisional)',
      )
      ..writeln()
      ..writeln(
        'Processed frames per second in each $windowSeconds-second window; '
        'min and median use full coaching windows only (all $windowSeconds '
        'seconds after the framing check, not the last partial second). '
        'Dropped = frames dropped by the busy flag.',
      )
      ..writeln()
      ..writeln(
        '| Log | Length s | Windows (fps) | Min fps | Median fps | Dropped |',
      )
      ..writeln('| --- | --- | --- | --- | --- | --- |');
    final allFull = <double>[];
    for (final l in logs) {
      final w = windows(l);
      final full = [
        for (final x in w)
          if (x.full) x.fps,
      ];
      allFull.addAll(full);
      final length = l.seconds.isEmpty ? 0 : l.seconds.last.second + 1;
      final list = [
        for (final x in w) '${x.fps.toStringAsFixed(1)}${x.full ? '' : '*'}',
      ].join(', ');
      final minFull = full.isEmpty
          ? null
          : full.reduce((a, b) => a < b ? a : b);
      b.writeln(
        '| ${_name(l)} | $length | $list | '
        '${minFull?.toStringAsFixed(1) ?? '-'} | '
        '${median(full)?.toStringAsFixed(1) ?? '-'} | '
        '${w.fold(0, (a, x) => a + x.dropped)} |',
      );
    }
    final minAll = allFull.isEmpty
        ? null
        : allFull.reduce((a, b) => a < b ? a : b);
    b
      ..writeln()
      ..writeln(
        '\\* not a full coaching window (partial, or partly before the '
        'framing check passed), not used for min or median.',
      )
      ..writeln()
      ..writeln(
        'All logs: ${allFull.length} full coaching windows, min '
        '${minAll?.toStringAsFixed(1) ?? '-'} fps, median '
        '${median(allFull)?.toStringAsFixed(1) ?? '-'} fps.',
      );
    return b.toString();
  }

  static String _name(TimingLog l) => l.source ?? l.exerciseId;
}
