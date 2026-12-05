import 'package:flutter/material.dart';

import '../../app/accessible_layout.dart';

/// The licence statement for public sector information used in the app (the
/// red-flag questions adapt NHS website pages, docs/content/red-flag-research.md
/// section 4). Shown only here; the app never attributes the questions to the
/// NHS.
const openGovernmentLicenceStatement =
    'Contains public sector information licensed under the Open Government '
    'Licence v3.0';

/// The bundled fonts and their licence (visual design spec section 3). The
/// licence texts ship in `assets/fonts/`.
const fontLicenceStatement =
    'Fonts: Inter (The Inter Project Authors) and Space Grotesk (The Space '
    'Grotesk Project Authors), both under the SIL Open Font License 1.1';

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
            Text(
              openGovernmentLicenceStatement,
              key: const ValueKey('licence_statement'),
            ),
            const SizedBox(height: 8),
            Text(fontLicenceStatement, key: const ValueKey('font_licence')),
          ],
        ),
      ),
    );
  }
}
