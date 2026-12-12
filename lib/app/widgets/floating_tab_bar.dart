import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// One tab of a [FloatingTabBar].
class FloatingTab {
  const FloatingTab({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// The floating tab bar (D54, D55): a white pill with a 1 px light grey
/// edge, ink icons and labels; a pill [Sizes.tabBarHeight] tall that
/// floats [Sizes.tabBarInset] in from the sides and bottom. The selected
/// tab is a blue pill with a white label; its label is also heavier
/// (600 against 400), so selection is never colour alone (principle 2).
///
/// Each tab is announced as a button with its label, and as selected when
/// it is the current tab.
/// The bar grows taller with large text rather than clipping, up to
/// [maxTextScale]: past that it would take the room the page needs (at
/// three times the text size on a small phone, over half the screen), so
/// its labels stop growing there, as the system tab bar's do.
class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onSelected,
  }) : assert(tabs.length >= 2);

  final List<FloatingTab> tabs;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// The largest text scale the labels follow (U2, developer to confirm).
  static const maxTextScale = 1.5;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    // Use the side margins for the labels on narrow phones at large text.
    final inset =
        MediaQuery.sizeOf(context).width < Sizes.regularPhoneWidth &&
            MediaQuery.textScalerOf(context).scale(1) > 1.25
        ? Spacing.s
        : Sizes.tabBarInset;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: maxTextScale,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          inset,
          0,
          inset,
          bottom > Sizes.tabBarInset ? bottom : Sizes.tabBarInset,
        ),
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: Container(
            constraints: const BoxConstraints(minHeight: Sizes.tabBarHeight),
            decoration: ShapeDecoration(
              color: colors.tabBar,
              shape: StadiumBorder(side: BorderSide(color: colors.tabBarEdge)),
              shadows: [
                BoxShadow(
                  color: colors.onTabBar.withValues(alpha: .10),
                  blurRadius: 24,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            padding: const EdgeInsets.all(Spacing.s),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, tab) in tabs.indexed)
                    Expanded(
                      child: _Tab(
                        tab: tab,
                        selected: i == currentIndex,
                        onTap: () => onSelected(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.tab, required this.selected, required this.onTap});

  final FloatingTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final fg = selected ? colors.onAccent : colors.onTabBar;
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(fontSize: 12, color: fg)
        .withWeight(selected ? FontWeight.w600 : FontWeight.w400);
    return Semantics(
      selected: selected,
      button: true,
      label: tab.label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('tab-${tab.label}'),
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Ink(
            decoration: ShapeDecoration(
              color: selected ? colors.accent : null,
              shape: const StadiumBorder(),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: Sizes.tabBarHeight - 2 * Spacing.s,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Spacing.xs,
                  vertical: Spacing.xs,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(tab.icon, size: Sizes.tabIcon, color: fg),
                    const SizedBox(height: 2),
                    Text(tab.label, textAlign: TextAlign.center, style: style),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
