import 'package:flutter/material.dart';

/// Where a red-flag "yes" ends (IQ-2). It has no button and no way back:
/// the router keeps every other route closed while this outcome stands
/// (NF-7).
class ProfessionalAdviceScreen extends StatelessWidget {
  const ProfessionalAdviceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ListView(
              children: [
                const SizedBox(height: 24),
                Text(
                  'Please see a professional first',
                  style: text.headlineMedium,
                ),
                const SizedBox(height: 16),
                Text(
                  "From your answers, this app isn't the right place to "
                  'start. Please see a doctor or physiotherapist before '
                  'beginning an exercise programme.',
                  style: text.bodyLarge,
                ),
                const SizedBox(height: 16),
                Text(
                  'No programme has been created. This is not a diagnosis: '
                  "the app can't tell what, if anything, is wrong.",
                  style: text.bodyLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
