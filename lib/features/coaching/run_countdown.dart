import 'dart:async';

import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';

import '../voice/voice_targets.dart';

/// A rest countdown in whole seconds (M9, R3) that calls [onOver] when it
/// runs out. It counts ticks of one second, so it waits while the app is
/// suspended and while [isPaused] says the run is paused.
///
/// It is a voice target (D58): "I'm ready" ends it now, and "add 30
/// seconds" lengthens it, ring included, up to [maxSeconds] left.
///
/// [builder] draws it from the time left and the total so far, and gets
/// the Start now action. Start now takes no taps for [tapGuard] after the
/// countdown opens: it sits where the live step's Finish was, so a quick
/// second tap there must not skip the rest.
class RunCountdown extends StatefulWidget {
  const RunCountdown({
    super.key,
    required this.seconds,
    required this.onOver,
    required this.builder,
    this.isPaused,
    this.onFiveLeft,
  });

  final int seconds;
  final VoidCallback onOver;
  final VoidCallback? onFiveLeft;
  final ValueGetter<bool>? isPaused;
  final Widget Function(
    BuildContext context,
    Duration left,
    Duration total,
    VoidCallback endNow,
  )
  builder;

  /// The most time a countdown can have left after "add": D52's longest
  /// rest.
  static const maxSeconds = DoseLimits.maxRestSeconds;

  static const tapGuard = Duration(milliseconds: 600);

  @override
  State<RunCountdown> createState() => _RunCountdownState();
}

class _RunCountdownState extends State<RunCountdown> {
  late int _left = widget.seconds;
  late int _total = widget.seconds;
  Timer? _timer;
  var _over = false;
  var _reminded = false;
  late final Timer _guard;
  var _guarded = true;

  bool get _paused => widget.isPaused?.call() ?? false;

  @override
  void initState() {
    super.initState();
    _guard = Timer(RunCountdown.tapGuard, () => _guarded = false);
    if (_left <= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _end());
    } else {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || _paused) return;
        setState(() => _left--);
        // One attempt per rest, even if extended through five again.
        if (_left == 5 && !_reminded) {
          _reminded = true;
          widget.onFiveLeft?.call();
        }
        if (_left <= 0) _end();
      });
    }
  }

  void _end() {
    if (_over || !mounted) return;
    _over = true;
    _timer?.cancel();
    widget.onOver();
  }

  void _endNow() {
    if (_paused) return;
    _end();
  }

  void _tapStart() {
    if (_guarded) return;
    _endNow();
  }

  int _add(int seconds) {
    if (_over || seconds <= 0) return 0;
    final added = (_left + seconds).clamp(0, RunCountdown.maxSeconds) - _left;
    if (added <= 0) return 0;
    setState(() {
      _left += added;
      _total += added;
    });
    return added;
  }

  @override
  void dispose() {
    _guard.cancel();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => VoiceTarget(
    onReady: _endNow,
    onAddRest: _add,
    child: widget.builder(
      context,
      Duration(seconds: _left),
      Duration(seconds: _total),
      _tapStart,
    ),
  );
}
