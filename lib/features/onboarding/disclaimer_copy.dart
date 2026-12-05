/// The disclaimer shown before first use (D43(g), used as drafted; ON-1).
///
/// App strings, as the welcome text is today, so the copy guard (NF-6)
/// scans them. M8 shows them on the disclaimer screen, which replaces the
/// welcome page; nothing shows them before then. The safety advice must
/// stay (CLAUDE.md hard rule): not a diagnosis or treatment, not a
/// replacement for a health professional, check before starting, stop if
/// it causes pain, dizziness or feels wrong.
library;

const disclaimerTitle = 'Before you start';

const disclaimerIntro =
    "This app guides you through exercises and gives feedback on your form "
    "using your phone's camera. It does not diagnose or treat any condition, "
    'and it does not replace advice from a health professional.';

/// Shown as a bulleted list, in this order.
const disclaimerPoints = [
  'Check with a doctor or physiotherapist before starting any new exercise '
      'programme.',
  'Stop if an exercise causes pain, dizziness or feels wrong, and speak to '
      'a health professional.',
  'Go at your own pace and stay within what feels comfortable.',
];

const disclaimerAccept = 'I understand';
