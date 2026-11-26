import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'content_screens.dart';
import 'intake_controller.dart';
import 'programme_content.dart';

/// Where a red-flag "yes" ends (IQ-2). Shows the advice for the most urgent
/// level answered "yes" (D27); the wording is data. It has no button and no
/// way back: the router keeps every other route closed while this outcome
/// stands (NF-7).
class ProfessionalAdviceScreen extends ConsumerWidget {
  const ProfessionalAdviceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(intakeControllerProvider).result;
    // The router only opens this screen after a red-flag "yes".
    if (result is! ProfessionalAdvice) return const SizedBox.shrink();
    final gate = ref.watch(contentGateProvider).value;
    final urgent = result.level == RedFlagLevel.urgent;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (gate is ContentReady && gate.showPlaceholderBanner)
                const PlaceholderContentBanner(),
              Expanded(
                child: ListView(
                  key: ValueKey('advice_${result.level.name}'),
                  padding: const EdgeInsets.all(24),
                  children: [
                    const SizedBox(height: 24),
                    if (urgent)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Icon(
                          Icons.warning_amber_rounded,
                          size: 48,
                          color: theme.colorScheme.error,
                        ),
                      ),
                    Text(
                      result.advice.title,
                      style: text.headlineMedium?.copyWith(
                        color: urgent ? theme.colorScheme.error : null,
                      ),
                    ),
                    for (final paragraph in result.advice.body) ...[
                      const SizedBox(height: 16),
                      Text(paragraph, style: text.bodyLarge),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'No programme has been created. This is not a '
                      "diagnosis: the app can't tell what, if anything, is "
                      'wrong.',
                      style: text.bodyLarge,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
