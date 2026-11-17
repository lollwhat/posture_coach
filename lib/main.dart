import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'features/onboarding/onboarding_controller.dart';
import 'features/onboarding/onboarding_record.dart';
import 'features/onboarding/settings_repository.dart';
import 'platform/storage/shared_preferences_settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Read what was accepted before the first frame, so the router never shows
  // a screen the user has not unlocked (ON-1).
  SettingsRepository settings;
  OnboardingRecord onboarding;
  try {
    settings = await SharedPreferencesSettingsRepository.open();
    onboarding = await settings.loadOnboarding();
  } catch (_) {
    // The store could not be opened or read (a wrongly typed stored value
    // is an Error, not an Exception). Start with nothing accepted, which is
    // the safe direction: onboarding is asked again.
    settings = InMemorySettingsRepository();
    onboarding = const OnboardingRecord();
  }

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
