/// The first-run intro (D62): three short cards after the disclaimer,
/// shown once. App strings, so the copy guard (NF-6) scans them. How the
/// app is used, never what it does for the user's body: no diagnosis,
/// cause, cure or performance claim.
library;

import '../coaching/camera_privacy_note.dart';

/// One card: a heading and a line or two under it.
typedef IntroCard = ({String title, String body});

/// In order. The third card's body is the camera-privacy statement word
/// for word (NF-4), as About's Privacy page and the setup step show it.
const introCards = <IntroCard>[
  (
    title: 'Set up your phone',
    body:
        'Prop your phone upright, about 2 metres away, with the front '
        'camera facing you. Each exercise tells you where to stand.',
  ),
  (
    title: 'It coaches as you go',
    body:
        "It counts your reps and gives form cues out loud. With voice "
        "commands on, you can say \"I'm ready\" or \"pause\" instead of "
        'touching the phone.',
  ),
  (title: 'Your camera stays private', body: cameraPrivacyStatement),
];

const introSkip = 'Skip';
const introNext = 'Next';
const introDone = 'Get started';
