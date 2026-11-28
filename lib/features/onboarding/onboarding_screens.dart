import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
import 'onboarding_controller.dart';

/// The whole of onboarding on one page (D28): a short introduction, the
/// disclaimer that must be accepted (ON-1) and the age confirmation (ON-2).
/// One tap accepts and confirms 18 or older; "under 18" ends onboarding.
/// The router keeps every other screen closed until then.
///
/// The camera-privacy explanation (ON-3) is not here: it is shown just
/// before the camera permission request, when the user first starts an
/// exercise (coaching screen).
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(onboardingControllerProvider.notifier);
    return _OnboardingPage(
      title: 'Welcome to Posture Coach',
      paragraphs: const [
        'Posture Coach guides you through exercises and gives feedback on '
            'how you move.',
        'It is not a medical device. It does not diagnose, treat or assess '
            'any condition, and it does not replace advice from a doctor or '
            'physiotherapist.',
        'If you are in pain, injured, or unsure whether exercise is right for '
            'you, speak to a qualified health professional first.',
        'Posture Coach is for adults aged 18 or older.',
      ],
      actions: [
        FilledButton(
          onPressed: controller.acceptAsAdult,
          child: const Text("I'm 18 or older and I accept"),
        ),
        OutlinedButton(
          onPressed: controller.declareUnderAge,
          child: const Text("I'm under 18"),
        ),
      ],
    );
  }
}

/// How long an onboarding page takes to fade in. The router uses it for the
/// page change, and the guard below waits for it to finish.
const onboardingTransition = Duration(milliseconds: 300);

/// ON-2: the end of onboarding for a user under 18. Offers no way forward.
class UnderAgeScreen extends StatelessWidget {
  const UnderAgeScreen({super.key});

  @override
  Widget build(BuildContext context) => const PopScope(
    canPop: false,
    child: _OnboardingPage(
      title: 'This app is for adults',
      paragraphs: [
        'Posture Coach was designed for people aged 18 or older, so you '
            "can't continue.",
        'If something about your posture concerns you, a parent, guardian '
            'or health professional is the right person to ask.',
      ],
      actions: [],
    ),
  );
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.title,
    required this.paragraphs,
    required this.actions,
  });

  final String title;
  final List<String> paragraphs;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scrollActions = actionsScrollWithContent(context);
    final buttons = [
      for (final action in actions) ...[const SizedBox(height: 12), action],
    ];
    return Scaffold(
      body: _SettledPointers(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      const SizedBox(height: 24),
                      ScreenHeading(title, style: text.headlineMedium),
                      for (final p in paragraphs) ...[
                        const SizedBox(height: 16),
                        Text(p, style: text.bodyLarge),
                      ],
                      if (scrollActions) ...buttons,
                    ],
                  ),
                ),
                if (!scrollActions) ...buttons,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ignores pointer input until this page's route has finished its enter
/// transition. Otherwise a second tap, aimed at the button of the previous
/// page that sat in the same place, lands on this page's buttons. Before
/// D28 put age on the welcome page, "I understand and accept" carried
/// through to "I am under 18" this way (ON-2, PR #14). The welcome page
/// still fades in when onboarding starts again after "Delete all my data",
/// over whatever button was under the finger. Applies to every onboarding
/// page, so a later change to the page order cannot bring the bug back.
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
