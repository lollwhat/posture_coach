import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// One tab of a [FloatingTabBar].
class FloatingTab {
  const FloatingTab({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// The floating black tab bar (D54): a pill [Sizes.tabBarHeight] tall that
/// floats [Sizes.tabBarInset] in from the sides and bottom. The selected
/// tab is a blue pill with a white label; its label is also heavier
/// (600 against 400), so selection is never colour alone (principle 2).
///
/// Each tab is announced as a button with its label, and as selected when
/// it is the current tab.
/// The bar grows taller with large text rather than clipping.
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

  @override
  Widget build(BuildContext context) {
    final colors = CoachColors.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Sizes.tabBarInset,
        0,
        Sizes.tabBarInset,
        bottom > Sizes.tabBarInset ? bottom : Sizes.tabBarInset,
      ),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: Sizes.tabBarHeight),
          decoration: ShapeDecoration(
            color: colors.tabBar,
            shape: const StadiumBorder(),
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
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      fontSize: 11,
      color: fg,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
    );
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
                    Icon(tab.icon, size: Sizes.icon, color: fg),
                    const SizedBox(height: Spacing.xs),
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
