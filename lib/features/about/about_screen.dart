import 'package:flutter/material.dart';

import '../../app/accessible_layout.dart';

/// The bundled font and its licence (visual design spec section 3, D56).
/// The licence text ships in `assets/fonts/`.
const fontLicenceStatement =
    'Font: Manrope (The Manrope Project Authors), under the SIL Open Font '
    'License 1.1';

/// About and credits. Reached from the history screen.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const AppBarTitle('About and credits')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // A section heading, not a page title: it grows with the text
            // under it, so it is never the smaller of the two.
            Semantics(
              container: true,
              header: true,
              child: Text('Credits', style: text.titleMedium),
            ),
            const SizedBox(height: 8),
            Text(fontLicenceStatement, key: const ValueKey('font_licence')),
          ],
        ),
      ),
    );
  }
}
