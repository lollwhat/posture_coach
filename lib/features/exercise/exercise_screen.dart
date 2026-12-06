import 'package:coach_core/coach_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/accessible_layout.dart';
import '../../app/routes.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/cards.dart';
import '../../app/widgets/info_chip.dart';
import '../../app/widgets/safety_note.dart';
import '../home/content_screens.dart';
import '../home/exercise_text.dart';
import 'demonstration.dart';
import 'demonstration_player.dart';
import 'set_offer.dart';

/// One exercise before coaching (D40, D42): name, dosage and camera view,
/// the setup steps, the learn note (what it works, what the cues watch for,
/// and the stop advice, D30), the set offer when there is one (D30,
/// developer's choice 3 Dec: here, before Start), and Start. The
/// demonstration (M12) sits after the setup steps when the exercise has one.
///
/// The router opens it only for an exercise on a home card with coaching
/// data (D16), so [catalogue] and [exercise] are that exercise's.
class ExerciseScreen extends ConsumerStatefulWidget {
  const ExerciseScreen({
    super.key,
    required this.catalogue,
    required this.exercise,
    this.showPlaceholderBanner = false,
  });

  /// Name and dosage (programme catalogue).
  final CatalogueExercise catalogue;

  /// Coaching data: camera view, setup steps, learn note.
  final ExerciseDefinition exercise;

  /// The content is a placeholder, allowed only in a debug build (D19).
  final bool showPlaceholderBanner;

  @override
  ConsumerState<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends ConsumerState<ExerciseScreen> {
  /// A coaching route is open; a second tap on Start (before the first push
  /// has shown) must not open another on top of it.
  var _coaching = false;

  /// An answer is being stored; the offer's buttons wait for it.
  var _answering = false;

  String get _id => widget.catalogue.id;

  Future<void> _start() async {
    if (_coaching) return;
    _coaching = true;
    try {
      // The coaching screen shows the camera-privacy note (ON-3) and asks
      // for camera access (ON-4) when it first needs the camera.
      await context.push<void>(Routes.coach(_id));
    } finally {
      _coaching = false;
    }
  }

  Future<void> _answer(ExerciseSetOffer offer, {required bool accepted}) async {
    if (_answering) return;
    setState(() => _answering = true);
    try {
      await ref.read(answerSetOfferProvider)(_id, offer, accepted: accepted);
      // Until the offer is read again, the provider still gives the old one
      // (Riverpod keeps the previous value while it reloads): its buttons
      // must stay off, or a second tap answers it again with the old level.
      await ref.read(exerciseSetOfferProvider(_id).future);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Your choice couldn't be saved. Please try again."),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _answering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final learn = widget.exercise.learn;
    final sets =
        ref.watch(exerciseSetLevelProvider(_id)).value?.sets ??
        SetProgression.startingSets;
    final offer = ref.watch(exerciseSetOfferProvider(_id)).value;
    // Nothing while it loads or if there is none; never blocks Start (M12).
    final demonstration = ref.watch(demonstrationProvider(_id)).value;
    final scrollActions = actionsScrollWithContent(context);
    final start = PrimaryButton(
      key: const ValueKey('start_exercise'),
      label: 'Start',
      onPressed: _start,
    );

    return Scaffold(
      appBar: AppBar(title: AppBarTitle(widget.catalogue.name)),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Pinned, unless large text needs the room (NF-8).
            if (widget.showPlaceholderBanner && !scrollActions)
              const PlaceholderContentBanner(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(Spacing.screen),
                children: [
                  if (widget.showPlaceholderBanner && scrollActions) ...[
                    const PlaceholderContentBanner(),
                    const SizedBox(height: Spacing.l),
                  ],
                  ScreenHeading(
                    widget.catalogue.name,
                    style: text.headlineMedium,
                  ),
                  const SizedBox(height: Spacing.m),
                  Wrap(
                    spacing: Spacing.s,
                    runSpacing: Spacing.s,
                    children: [
                      InfoChip(
                        label: dosageText(widget.catalogue.dosage, sets: sets),
                      ),
                      InfoChip(
                        label: cameraViewText(widget.exercise.cameraView),
                      ),
                    ],
                  ),
                  if (offer != null) ...[
                    const SizedBox(height: Spacing.l),
                    SetOfferCard(
                      key: const ValueKey('set_offer'),
                      message: setOfferText(
                        offer.after.feelRating!,
                        offer.sets,
                      ),
                      keepLabel:
                          'Keep ${offer.level.sets} '
                          '${offer.level.sets == 1 ? 'set' : 'sets'}',
                      onKeep: _answering
                          ? null
                          : () => _answer(offer, accepted: false),
                      acceptLabel: 'Do ${offer.sets} sets',
                      onAccept: _answering
                          ? null
                          : () => _answer(offer, accepted: true),
                    ),
                  ],
                  const SizedBox(height: Spacing.xl),
                  const _SectionHeading('How to set up'),
                  for (final (i, step) in widget.exercise.setup.steps.indexed)
                    _Numbered(i + 1, step),
                  if (demonstration != null) ...[
                    const SizedBox(height: Spacing.xl),
                    DemonstrationPlayer(
                      clip: demonstration,
                      exerciseName: widget.catalogue.name,
                      // Coaching uses the front camera only (D14), and its
                      // preview is mirrored; the figure matches it.
                      mirrorDisplay: true,
                    ),
                  ],
                  if (learn != null) ...[
                    const SizedBox(height: Spacing.xl),
                    const _SectionHeading('What it works'),
                    for (final w in learn.works) _Listed(w),
                    if (learn.mistakes.isNotEmpty) ...[
                      const SizedBox(height: Spacing.xl),
                      const _SectionHeading('What the cues watch for'),
                      for (final m in learn.mistakes) _Listed(m.text),
                    ],
                    const SizedBox(height: Spacing.xl),
                    // D30: always visible, never collapsed (CLAUDE.md hard
                    // rule, visual spec principle 5).
                    SafetyNote(
                      key: const ValueKey('stop_note'),
                      icon: Icons.health_and_safety_outlined,
                      text: learn.stop,
                    ),
                  ],
                  if (scrollActions) ...[
                    const SizedBox(height: Spacing.xl),
                    start,
                  ],
                ],
              ),
            ),
            if (!scrollActions)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.screen,
                  Spacing.s,
                  Spacing.screen,
                  Spacing.screen,
                ),
                child: start,
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Spacing.s),
    child: Semantics(
      container: true,
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

/// A setup step: "1." then the text, read as one item.
class _Numbered extends StatelessWidget {
  const _Numbered(this.number, this.text);

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: Spacing.s),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: Spacing.s),
              child: Text('$number.', style: style),
            ),
            Expanded(child: Text(text, style: style)),
          ],
        ),
      ),
    );
  }
}

/// A short phrase in a list, with a bullet that screen readers skip.
class _Listed extends StatelessWidget {
  const _Listed(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Text('•  ', style: style)),
          Expanded(child: Text(text, style: style)),
        ],
      ),
    );
  }
}
