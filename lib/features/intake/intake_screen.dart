import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/dev_tools.dart';
import 'content_screens.dart';
import 'intake_controller.dart';
import 'programme_content.dart';

/// The intake route. Runs the questionnaire only if the content gate allows
/// it; otherwise shows a stop screen (D19).
class IntakeGateScreen extends ConsumerWidget {
  const IntakeGateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gate = ref.watch(contentGateProvider);
    return switch (gate) {
      AsyncData(:final value) => switch (value) {
        ContentReady(:final engine, :final showPlaceholderBanner) =>
          IntakeScreen(
            questionnaire: engine.questionnaire,
            showPlaceholderBanner: showPlaceholderBanner,
          ),
        ContentNotReady() => const ContentStopScreen.notReady(),
        ContentLoadFailed(:final detail) => ContentStopScreen.loadFailed(
          detail: detail,
        ),
      },
      AsyncError(:final error) => ContentStopScreen.loadFailed(
        detail: '$error',
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

/// The questionnaire, drawn entirely from [questionnaire] (RE-3): regions,
/// then red-flag questions, then context and emphasis questions.
class IntakeScreen extends ConsumerWidget {
  const IntakeScreen({
    super.key,
    required this.questionnaire,
    this.showPlaceholderBanner = false,
  });

  final IntakeQuestionnaire questionnaire;
  final bool showPlaceholderBanner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(intakeControllerProvider);
    final controller = ref.read(intakeControllerProvider.notifier);
    final onFirstPage = state.step == IntakeStep.regions;

    final (title, body, nextLabel, onNext) = switch (state.step) {
      IntakeStep.regions => (
        'What would you like to work on?',
        _RegionsPage(questionnaire, state, controller),
        'Continue',
        state.canLeaveRegions ? controller.submitRegions : null,
      ),
      IntakeStep.redFlags => (
        'A few safety questions',
        _RedFlagsPage(questionnaire, state, controller),
        'Continue',
        questionnaire.redFlagQuestions.every(
              (q) => state.redFlagAnswers.containsKey(q.id),
            )
            ? controller.submit
            : null,
      ),
      IntakeStep.questions => (
        'About you',
        _QuestionsPage(questionnaire, state, controller),
        'See my programme',
        questionnaire
                .questionsFor(state.regions)
                .every((q) => state.answers.containsKey(q.id))
            ? controller.submit
            : null,
      ),
    };

    return PopScope(
      canPop: onFirstPage,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) controller.back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: onFirstPage ? null : BackButton(onPressed: controller.back),
          title: Text(
            'Step ${state.step.index + 1} of ${IntakeStep.values.length}',
          ),
          actions: const [DevToolsButton()],
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showPlaceholderBanner) const PlaceholderContentBanner(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    body,
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(onPressed: onNext, child: Text(nextLabel)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RegionsPage extends StatelessWidget {
  const _RegionsPage(this.questionnaire, this.state, this.controller);

  final IntakeQuestionnaire questionnaire;
  final IntakeState state;
  final IntakeController controller;

  @override
  Widget build(BuildContext context) {
    final full = state.regions.length >= IntakeResponse.maxRegions;
    final most = questionnaire.regions.length < IntakeResponse.maxRegions
        ? questionnaire.regions.length
        : IntakeResponse.maxRegions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(most == 1 ? 'Choose one area.' : 'Choose 1 or $most areas.'),
        const SizedBox(height: 8),
        for (final region in questionnaire.regions)
          CheckboxListTile(
            key: ValueKey('region_${region.id}'),
            title: Text(region.label),
            value: state.regions.contains(region.id),
            // A further region cannot be added once the limit is reached.
            enabled: state.regions.contains(region.id) || !full,
            onChanged: (_) => controller.toggleRegion(region.id),
          ),
      ],
    );
  }
}

class _RedFlagsPage extends StatelessWidget {
  const _RedFlagsPage(this.questionnaire, this.state, this.controller);

  final IntakeQuestionnaire questionnaire;
  final IntakeState state;
  final IntakeController controller;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Please answer every question.'),
      for (final q in questionnaire.redFlagQuestions)
        _ChoiceQuestion(
          questionId: q.id,
          text: q.text,
          // Yes and no are fixed in code, as in the rule engine.
          options: const [('yes', 'Yes'), ('no', 'No')],
          selected: switch (state.redFlagAnswers[q.id]) {
            true => 'yes',
            false => 'no',
            null => null,
          },
          onSelected: (id) => controller.answerRedFlag(q.id, yes: id == 'yes'),
        ),
    ],
  );
}

class _QuestionsPage extends StatelessWidget {
  const _QuestionsPage(this.questionnaire, this.state, this.controller);

  final IntakeQuestionnaire questionnaire;
  final IntakeState state;
  final IntakeController controller;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final q in questionnaire.questionsFor(state.regions))
        _ChoiceQuestion(
          questionId: q.id,
          text: q.text,
          options: [for (final o in q.options) (o.id, o.label)],
          selected: state.answers[q.id],
          onSelected: (id) => controller.answer(q.id, id),
        ),
    ],
  );
}

/// One single-choice question.
class _ChoiceQuestion extends StatelessWidget {
  const _ChoiceQuestion({
    required this.questionId,
    required this.text,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String questionId;
  final String text;

  /// (option id, label) in display order.
  final List<(String, String)> options;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: Theme.of(context).textTheme.titleMedium),
          for (final (id, label) in options)
            ListTile(
              key: ValueKey('${questionId}_$id'),
              contentPadding: EdgeInsets.zero,
              selected: selected == id,
              leading: Icon(
                selected == id
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
              ),
              title: Text(label),
              onTap: () => onSelected(id),
            ),
        ],
      ),
    );
  }
}
