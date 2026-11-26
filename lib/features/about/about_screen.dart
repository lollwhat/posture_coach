import 'package:flutter/material.dart';

/// The licence statement for public sector information used in the app (the
/// red-flag questions adapt NHS website pages, docs/content/red-flag-research.md
/// section 4). Shown only here; the app never attributes the questions to the
/// NHS.
const openGovernmentLicenceStatement =
    'Contains public sector information licensed under the Open Government '
    'Licence v3.0';

/// About and credits. Reached from the history screen.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('About and credits')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Credits', style: text.titleMedium),
            const SizedBox(height: 8),
            Text(
              openGovernmentLicenceStatement,
              key: const ValueKey('licence_statement'),
            ),
          ],
        ),
      ),
    );
  }
}
