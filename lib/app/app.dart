import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme/app_theme.dart';

class PostureCoachApp extends ConsumerWidget {
  const PostureCoachApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Posture Coach',
      // B3 is light only for now (D45); a dark theme may follow.
      theme: buildAppTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
