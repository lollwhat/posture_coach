import 'package:flutter/widgets.dart';

/// What a screen part does with a voice command (D58). The run screen
/// handles Pause and Resume itself; "ready" and "add rest" go to the part
/// showing now: the newest [VoiceTarget] still on screen.
class VoiceHandlers {
  const VoiceHandlers({
    this.onReady,
    this.onAddRest,
    this.readyAfterResume = false,
  });

  /// "I'm ready": start what this part is waiting for.
  final VoidCallback? onReady;

  /// "Add 30 seconds": lengthen this part's countdown. Returns the seconds
  /// actually added (less near the longest rest, 0 at it).
  final int Function(int seconds)? onAddRest;

  /// Saying "ready" while the run is paused resumes it; if this is set, the
  /// same words then also go to [onReady]. The set's setup step sets it:
  /// a pause sends a live set back to setup (R3), so "I'm ready, carry on"
  /// should start counting again, not just close the pause sheet.
  final bool readyAfterResume;
}

/// The voice targets on screen, newest last.
class VoiceTargets {
  final _stack = <Object>[];
  final _handlers = <Object, VoiceHandlers>{};

  void _add(Object key, VoiceHandlers handlers) {
    _stack
      ..remove(key)
      ..add(key);
    _handlers[key] = handlers;
  }

  void _update(Object key, VoiceHandlers handlers) {
    if (_handlers.containsKey(key)) _handlers[key] = handlers;
  }

  void _remove(Object key) {
    _stack.remove(key);
    _handlers.remove(key);
  }

  /// The handlers of the newest target, or `null` with none on screen.
  VoiceHandlers? get current => _stack.isEmpty ? null : _handlers[_stack.last];

  /// Sends "ready" to the newest target that takes it. Whether one did.
  bool ready() {
    final onReady = current?.onReady;
    if (onReady == null) return false;
    onReady();
    return true;
  }

  /// Sends "add [seconds]" to the newest target that takes it: the seconds
  /// it added, or `null` if no target takes it.
  int? addRest(int seconds) => current?.onAddRest?.call(seconds);
}

/// Gives the run's [VoiceTargets] to the [VoiceTarget]s below it.
class VoiceScope extends InheritedWidget {
  const VoiceScope({super.key, required this.targets, required super.child});

  final VoiceTargets targets;

  static VoiceTargets? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<VoiceScope>()?.targets;

  @override
  bool updateShouldNotify(VoiceScope oldWidget) =>
      !identical(targets, oldWidget.targets);
}

/// Registers [handlers] with the nearest [VoiceScope] while this widget is
/// on screen, as the newest target. Outside a scope it does nothing, so
/// screens work the same without voice.
class VoiceTarget extends StatefulWidget {
  const VoiceTarget({
    super.key,
    required this.child,
    this.onReady,
    this.onAddRest,
    this.readyAfterResume = false,
  });

  final Widget child;
  final VoidCallback? onReady;
  final int Function(int seconds)? onAddRest;
  final bool readyAfterResume;

  @override
  State<VoiceTarget> createState() => _VoiceTargetState();
}

class _VoiceTargetState extends State<VoiceTarget> {
  VoiceTargets? _targets;

  VoiceHandlers get _handlers => VoiceHandlers(
    onReady: widget.onReady,
    onAddRest: widget.onAddRest,
    readyAfterResume: widget.readyAfterResume,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final targets = VoiceScope.maybeOf(context);
    if (identical(targets, _targets)) return;
    _targets?._remove(this);
    _targets = targets?.._add(this, _handlers);
  }

  @override
  void didUpdateWidget(VoiceTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _targets?._update(this, _handlers);
  }

  @override
  void dispose() {
    _targets?._remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
