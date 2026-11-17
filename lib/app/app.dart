import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';

class PostureCoachApp extends ConsumerWidget {
  const PostureCoachApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Posture Coach',
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.teal)),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
