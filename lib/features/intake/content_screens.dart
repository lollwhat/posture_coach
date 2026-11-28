import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/accessible_layout.dart';
import '../../app/dev_tools.dart';

/// Strip shown above intake and the programme when a debug build runs on
/// placeholder content (D19).
class PlaceholderContentBanner extends StatelessWidget {
  const PlaceholderContentBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.errorContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        'PLACEHOLDER CONTENT · debug build only · not for users',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: scheme.onErrorContainer,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// A full-screen stop with no way forward: the content is not ready for
/// users, or it could not be loaded (D19).
class ContentStopScreen extends StatelessWidget {
  const ContentStopScreen.notReady({super.key})
    : title = 'Content not ready',
      message =
          'The questions and exercises in this version are still being '
          "prepared, so the app can't continue yet.",
      detail = null;

  const ContentStopScreen.loadFailed({super.key, this.detail})
    : title = "The app can't continue",
      message =
          "The app's questions and exercises could not be loaded, so it "
          "can't build a programme. Reinstalling the app may help.";

  final String title;
  final String message;

  /// Developer detail, shown in debug builds only.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(actions: const [DevToolsButton()]),
      body: SafeArea(
        // A list: it scrolls at large text sizes, and a screen reader reads
        // its items one at a time, in order.
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            ScreenHeading(title, style: text.headlineMedium),
            const SizedBox(height: 16),
            Text(message, style: text.bodyLarge),
            if (kDebugMode && detail != null) ...[
              const SizedBox(height: 16),
              Text(detail!, style: text.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
