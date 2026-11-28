import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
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
    final banner = gate is ContentReady && gate.showPlaceholderBanner
        ? const PlaceholderContentBanner()
        : null;
    final scrollBanner = actionsScrollWithContent(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!scrollBanner) ?banner,
              Expanded(
                child: ListView(
                  key: ValueKey('advice_${result.level.name}'),
                  children: [
                    if (scrollBanner) ?banner,
                    const SizedBox(height: 48),
                    // Each piece is its own list item, so a screen reader
                    // reads them one at a time.
                    for (final item in [
                      // Decorative: the title says what it stands for.
                      if (urgent)
                        ExcludeSemantics(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Icon(
                              Icons.warning_amber_rounded,
                              size: 48,
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ),
                      ScreenHeading(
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
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: item,
                      ),
                    const SizedBox(height: 24),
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
