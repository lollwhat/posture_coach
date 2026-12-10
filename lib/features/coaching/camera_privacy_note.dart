import 'package:flutter/material.dart';

import '../../app/widgets/buttons.dart';
import '../../app/widgets/note_page.dart';

/// Where camera frames go (NF-4). Also shown on About.
const cameraPrivacyStatement =
    'Camera frames are processed on this phone. They are never stored and '
    'never sent anywhere.';

/// ON-3: how the camera is used, shown once before the first camera
/// permission request (D28), before coaching. D54 white page (U3).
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
  Widget build(BuildContext context) => NotePage(
    appBarTitle: title,
    heading: 'Your camera stays private',
    action: PrimaryButton(
      key: const Key('camera-privacy-continue'),
      label: 'Continue',
      onPressed: onContinue,
    ),
    children: [
      NoteRow(text: purpose, icon: Icons.videocam_outlined),
      const NoteRow(text: cameraPrivacyStatement, icon: Icons.lock_outline),
      NoteRow(
        text:
            'Your phone will ask you to allow camera access when '
            '$startsWhen.',
        icon: Icons.phone_iphone,
      ),
    ],
  );
}
