import 'package:flutter/material.dart';

import 'features/coaching/pose_spike/pose_spike_screen.dart';

void main() {
  runApp(const PostureCoachApp());
}

class PostureCoachApp extends StatelessWidget {
  const PostureCoachApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Posture Coach',
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.teal)),
      home: const _DevHome(),
    );
  }
}

/// Temporary developer home until onboarding (Increment 2) exists.
class _DevHome extends StatelessWidget {
  const _DevHome();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Posture Coach (dev)')),
      body: Center(
        child: FilledButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const PoseSpikeScreen()),
          ),
          child: const Text('Pose spike'),
        ),
      ),
    );
  }
}
