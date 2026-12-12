import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/home/home_content.dart';
import 'widgets/floating_tab_bar.dart';

/// The tabs of the app shell, in order (D51): each is a branch of the
/// router's `StatefulShellRoute` and keeps its own stack.
const appTabs = [
  FloatingTab(icon: Icons.home_outlined, label: 'Home'),
  FloatingTab(icon: Icons.directions_run_rounded, label: 'Exercises'),
  FloatingTab(icon: Icons.history, label: 'History'),
];

/// The app shell (D51, D54, D55): the current tab's stack, with the
/// floating tab bar over it. Content scrolls under the bar; the bar's
/// height is added to the bottom padding the tab's pages see, so their
/// last item can scroll clear of it.
///
/// Tapping the current tab again goes back to the start of its stack.
/// Coaching, the change-over and the summaries open above the shell, with
/// no tab bar.
///
/// The bar shows only once the content gate (D19) lets the app run: while
/// the content loads, and on the stop screens, there is no way forward.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(homeContentGateProvider).value is HomeContentReady;
    if (!ready) return shell;
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: FloatingTabBar(
        key: const ValueKey('tab_bar'),
        tabs: appTabs,
        currentIndex: shell.currentIndex,
        onSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}
