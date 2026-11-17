import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'onboarding_controller.dart';

/// ON-1: the app is not diagnosis or treatment. Must be accepted before any
/// other screen is reachable; the router enforces that.
class DisclaimerScreen extends ConsumerWidget {
  const DisclaimerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _OnboardingPage(
    title: 'Before you start',
    paragraphs: const [
      'Posture Coach guides you through exercises and gives feedback on how '
          'you move.',
      'It is not a medical device. It does not diagnose, treat or assess '
          'any condition, and it does not replace advice from a doctor or '
          'physiotherapist.',
      'If you are in pain, injured, or unsure whether exercise is right for '
          'you, speak to a qualified health professional first.',
    ],
    actions: [
      FilledButton(
        onPressed: () =>
            ref.read(onboardingControllerProvider.notifier).acceptDisclaimer(),
        child: const Text('I understand and accept'),
      ),
    ],
  );
}

/// ON-2: confirm the user is 18 or older.
class AgeScreen extends ConsumerWidget {
  const AgeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(onboardingControllerProvider.notifier);
    return _OnboardingPage(
      title: 'Are you 18 or older?',
      paragraphs: const ['Posture Coach is for adults only.'],
      actions: [
        FilledButton(
          onPressed: controller.confirmAdult,
          child: const Text('I am 18 or older'),
        ),
        OutlinedButton(
          onPressed: controller.declareUnderAge,
          child: const Text('I am under 18'),
        ),
      ],
    );
  }
}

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

/// ON-3: how the camera is used, shown before any camera permission request
/// (the coaching screen asks for permission when it is first needed, ON-4).
class CameraPrivacyScreen extends ConsumerWidget {
  const CameraPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => _OnboardingPage(
    title: 'Your camera stays private',
    paragraphs: const [
      'During an exercise the app uses the camera to follow how you move.',
      'Camera frames are processed on this phone. They are never stored '
          'and never sent anywhere.',
      'The app will ask for camera permission when you start your first '
          'exercise.',
    ],
    actions: [
      FilledButton(
        onPressed: () => ref
            .read(onboardingControllerProvider.notifier)
            .acknowledgePrivacy(),
        child: const Text('Continue'),
      ),
    ],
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
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  children: [
                    const SizedBox(height: 24),
                    Text(title, style: text.headlineMedium),
                    for (final p in paragraphs) ...[
                      const SizedBox(height: 16),
                      Text(p, style: text.bodyLarge),
                    ],
                  ],
                ),
              ),
              for (final action in actions) ...[
                const SizedBox(height: 12),
                action,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
