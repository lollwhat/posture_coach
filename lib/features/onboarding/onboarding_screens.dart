import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import 'disclaimer_copy.dart';
import 'onboarding_controller.dart';

/// The whole of onboarding (ON-1, D43(g)): what the app does and does not
/// do, and the safety advice, accepted with one tap. The router keeps every
/// other screen closed until then. There is no age check (D43(d)).
///
/// The camera-privacy explanation (ON-3) is not here: it is shown just
/// before the camera permission request, when the user first starts an
/// exercise (coaching screen).
class DisclaimerScreen extends ConsumerWidget {
  const DisclaimerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final scrollActions = actionsScrollWithContent(context);
    final accept = PrimaryButton(
      key: const ValueKey('accept_disclaimer'),
      label: disclaimerAccept,
      onPressed: ref
          .read(onboardingControllerProvider.notifier)
          .acceptDisclaimer,
    );
    // Safety text at full contrast, never collapsed (visual spec principle 5).
    final body = text.bodyLarge?.copyWith(color: scheme.onSurface);
    return Scaffold(
      body: _SettledPointers(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Spacing.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      const SizedBox(height: Spacing.xl),
                      ScreenHeading(
                        disclaimerTitle,
                        style: text.headlineMedium,
                      ),
                      const SizedBox(height: Spacing.l),
                      Text(disclaimerIntro, style: body),
                      for (final point in disclaimerPoints) ...[
                        const SizedBox(height: Spacing.m),
                        _Bullet(point, style: body),
                      ],
                      if (scrollActions) ...[
                        const SizedBox(height: Spacing.xl),
                        accept,
                      ],
                    ],
                  ),
                ),
                if (!scrollActions) ...[
                  const SizedBox(height: Spacing.m),
                  accept,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One advice line with a bullet that screen readers skip.
class _Bullet extends StatelessWidget {
  const _Bullet(this.text, {this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ExcludeSemantics(child: Text('•  ', style: style)),
      Expanded(child: Text(text, style: style)),
    ],
  );
}

/// How long an onboarding page takes to fade in. The router uses it for the
/// page change, and the guard below waits for it to finish.
const onboardingTransition = Duration(milliseconds: 300);

/// Ignores pointer input until this page's route has finished its enter
/// transition. Otherwise a second tap, aimed at the button of the previous
/// page that sat in the same place, lands on this page's buttons: "I
/// understand and accept" once carried through to "I am under 18" this way
/// (PR #14). The disclaimer still fades in when onboarding starts again
/// after "Delete all my data", over whatever button was under the finger,
/// so a stray tap must not accept it unread (ON-1).
class _SettledPointers extends StatefulWidget {
  const _SettledPointers({required this.child});

  final Widget child;

  @override
  State<_SettledPointers> createState() => _SettledPointersState();
}

class _SettledPointersState extends State<_SettledPointers> {
  Animation<double>? _animation;
  bool _settled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animation = ModalRoute.of(context)?.animation;
    if (identical(animation, _animation)) return;
    _animation?.removeStatusListener(_onStatus);
    _animation = animation;
    _settled = false;
    animation?.addStatusListener(_onStatus);
    // The route's status can read "completed" while it is still being built
    // and only starts moving a frame later, so check once the frame is done.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _checkSettled(animation),
    );
  }

  void _checkSettled(Animation<double>? animation) {
    if (!mounted || !identical(animation, _animation)) return;
    if (animation == null || animation.isCompleted) _markSettled();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _markSettled();
  }

  void _markSettled() {
    if (!mounted || _settled) return;
    setState(() => _settled = true);
  }

  @override
  void dispose() {
    _animation?.removeStatusListener(_onStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: !_settled, child: widget.child);
}
