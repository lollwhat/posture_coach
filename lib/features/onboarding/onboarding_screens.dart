import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/accessible_layout.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/tokens.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/movement_frame.dart';
import '../../app/widgets/note_page.dart';
import 'disclaimer_copy.dart';
import 'intro_copy.dart';
import 'onboarding_controller.dart';

/// The whole of onboarding (ON-1, D43(g)): what the app does and does not
/// do, and the safety advice, accepted with one tap. The router keeps every
/// other screen closed until then. There is no age check (D43(d)).
///
/// The camera-privacy explanation (ON-3) is not here: it is shown just
/// before the camera permission request, when the user first starts an
/// exercise (coaching screen).
class DisclaimerScreen extends ConsumerWidget {
  const DisclaimerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Safety text at full contrast, never collapsed (visual spec principle
    // 5); the copy itself is unchanged (CLAUDE.md hard rule).
    return _SettledPointers(
      child: NotePage(
        heading: disclaimerTitle,
        showAppBar: false,
        actionScrollsAtLargeText: true,
        action: PrimaryButton(
          key: const ValueKey('accept_disclaimer'),
          label: disclaimerAccept,
          onPressed: ref
              .read(onboardingControllerProvider.notifier)
              .acceptDisclaimer,
        ),
        children: [
          const NoteText(disclaimerIntro),
          for (final (i, point) in disclaimerPoints.indexed)
            NoteRow(
              text: point,
              icon: i < _pointIcons.length ? _pointIcons[i] : null,
            ),
        ],
      ),
    );
  }
}

/// One icon per [disclaimerPoints] line, in order. Decorative.
const _pointIcons = [
  Icons.medical_services_outlined,
  Icons.front_hand_outlined,
  Icons.self_improvement,
];

/// The first-run intro (D62): three cards after the disclaimer, shown
/// once ([introCards]). Swipe or Next moves on; Skip, or Get started on
/// the last card, ends it and the router goes home. Each card fits a
/// 390 × 844 phone at the default text size and scrolls at large text.
class IntroScreen extends ConsumerStatefulWidget {
  const IntroScreen({super.key});

  @override
  ConsumerState<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends ConsumerState<IntroScreen> {
  final _pages = PageController();
  var _page = 0;

  bool get _last => _page == introCards.length - 1;

  void _finish() =>
      ref.read(onboardingControllerProvider.notifier).finishIntro();

  void _next() => _pages.nextPage(
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    return _SettledPointers(
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.screen,
              Spacing.s,
              Spacing.screen,
              Spacing.l,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  // Kept in place on the last card, where Get started
                  // does the same, so nothing jumps.
                  child: Visibility(
                    visible: !_last,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: TextButton(
                      key: const ValueKey('intro_skip'),
                      style: TextButton.styleFrom(
                        foregroundColor: secondary,
                        minimumSize: const Size(
                          Sizes.minTapTarget,
                          Sizes.minTapTarget,
                        ),
                      ),
                      onPressed: _finish,
                      child: const Text(introSkip),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView(
                    key: const ValueKey('intro_pages'),
                    controller: _pages,
                    onPageChanged: (i) => setState(() => _page = i),
                    children: [
                      for (final (i, card) in introCards.indexed)
                        _IntroCardView(
                          key: ValueKey('intro_card_$i'),
                          card: card,
                          icon: _introIcons[i],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: Spacing.m),
                _IntroDots(count: introCards.length, current: _page),
                const SizedBox(height: Spacing.l),
                PrimaryButton(
                  key: const ValueKey('intro_next'),
                  label: _last ? introDone : introNext,
                  onPressed: _last ? _finish : _next,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One icon per [introCards] card, in order. Decorative.
const _introIcons = [
  Icons.phone_iphone,
  Icons.record_voice_over_outlined,
  Icons.lock_outline,
];

class _IntroCardView extends StatelessWidget {
  const _IntroCardView({super.key, required this.card, required this.icon});

  final IntroCard card;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(
                child: Center(
                  child: MovementFrame(
                    size: constraints.maxHeight < 400 ? 112 : 184,
                    child: Icon(icon, size: 64, color: colors.accent),
                  ),
                ),
              ),
              const SizedBox(height: Spacing.xl),
              ScreenHeading(card.title, style: text.headlineMedium),
              const SizedBox(height: Spacing.m),
              Text(
                card.body,
                style: text.bodyLarge?.copyWith(
                  color: colors.inkSecondary,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Which card shows, as dots; read as "Card 1 of 3".
class _IntroDots extends StatelessWidget {
  const _IntroDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    return Semantics(
      key: const ValueKey('intro_dots'),
      container: true,
      label: 'Card ${current + 1} of $count',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            Container(
              width: i == current ? 24 : 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: Spacing.xs),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Spacing.s),
                color: i == current ? colors.accent : colors.line,
              ),
            ),
        ],
      ),
    );
  }
}

/// How long an onboarding page takes to fade in. The router uses it for the
/// page change, and the guard below waits for it to finish.
const onboardingTransition = Duration(milliseconds: 300);

/// Ignores pointer input until this page's route has finished its enter
/// transition. Otherwise a second tap, aimed at the button of the previous
/// page that sat in the same place, lands on this page's buttons: "I
/// understand and accept" once carried through to "I am under 18" this way
/// (PR #14). The disclaimer still fades in when onboarding starts again
/// after "Delete all my data", over whatever button was under the finger,
/// so a stray tap must not accept it unread (ON-1).
class _SettledPointers extends StatefulWidget {
  const _SettledPointers({required this.child});

  final Widget child;

  @override
  State<_SettledPointers> createState() => _SettledPointersState();
}

class _SettledPointersState extends State<_SettledPointers> {
  Animation<double>? _animation;
  bool _settled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animation = ModalRoute.of(context)?.animation;
    if (identical(animation, _animation)) return;
    _animation?.removeStatusListener(_onStatus);
    _animation = animation;
    _settled = false;
    animation?.addStatusListener(_onStatus);
    // The route's status can read "completed" while it is still being built
    // and only starts moving a frame later, so check once the frame is done.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _checkSettled(animation),
    );
  }

  void _checkSettled(Animation<double>? animation) {
    if (!mounted || !identical(animation, _animation)) return;
    if (animation == null || animation.isCompleted) _markSettled();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _markSettled();
  }

  void _markSettled() {
    if (!mounted || _settled) return;
    setState(() => _settled = true);
  }

  @override
  void dispose() {
    _animation?.removeStatusListener(_onStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: !_settled, child: widget.child);
}
