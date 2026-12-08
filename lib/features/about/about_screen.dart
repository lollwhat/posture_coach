import 'package:flutter/material.dart';

import '../../app/widgets/note_page.dart';

/// The bundled font and its licence (visual design spec section 3, D56).
/// The licence text ships in `assets/fonts/`.
const fontLicenceStatement =
    'Font: Manrope (The Manrope Project Authors), under the SIL Open Font '
    'License 1.1';

/// About and credits (D54 white page, U3). Reached from the history screen.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => const NotePage(
    heading: 'About and credits',
    children: [
      // A section heading, not a page title: it grows with the text under
      // it, so it is never the smaller of the two.
      NoteSectionHeading('Credits'),
      NoteRow(
        text: fontLicenceStatement,
        icon: Icons.text_fields,
        textKey: ValueKey('font_licence'),
      ),
    ],
  );
}
