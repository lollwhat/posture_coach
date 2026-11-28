import 'package:flutter/material.dart';

/// ON-3: how the camera is used, shown once before the first camera
/// permission request (D28). Shared by coaching and the posture check
/// (HE-5); both store that it was seen in the same onboarding flag.
class CameraPrivacyNote extends StatelessWidget {
  const CameraPrivacyNote({
    super.key,
    required this.title,
    required this.purpose,
    required this.startsWhen,
    required this.onContinue,
  });

  /// App bar title.
  final String title;

  /// What the camera is for here, as one sentence.
  final String purpose;

  /// When the permission prompt appears, e.g. "the exercise starts".
  final String startsWhen;

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Your camera stays private',
                style: theme.textTheme.headlineSmall,
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final p in [
                      purpose,
                      'Camera frames are processed on this phone. They are '
                          'never stored and never sent anywhere.',
                      'Your phone will ask you to allow camera access when '
                          '$startsWhen.',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(p, style: theme.textTheme.bodyLarge),
                      ),
                  ],
                ),
              ),
              FilledButton(
                key: const Key('camera-privacy-continue'),
                onPressed: onContinue,
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
