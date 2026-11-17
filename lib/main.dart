import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'features/onboarding/onboarding_controller.dart';
import 'features/onboarding/settings_repository.dart';
import 'platform/storage/shared_preferences_settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Read what was accepted before the first frame, so the router never shows
  // a screen the user has not unlocked (ON-1).
  SettingsRepository settings;
  try {
    settings = await SharedPreferencesSettingsRepository.open();
  } on Exception {
    // Without the store, onboarding is asked again on every launch.
    settings = InMemorySettingsRepository();
  }
  final onboarding = await settings.loadOnboarding();

  runApp(
    ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settings),
        initialOnboardingProvider.overrideWithValue(onboarding),
      ],
      child: const PostureCoachApp(),
    ),
  );
}
