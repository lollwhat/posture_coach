import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/dev_tools.dart';
import 'features/coaching/coaching_providers.dart';
import 'features/history/history_providers.dart';
import 'features/history/user_data_store.dart';
import 'features/onboarding/onboarding_controller.dart';
import 'features/onboarding/onboarding_record.dart';
import 'features/onboarding/settings_repository.dart';
import 'platform/storage/shared_preferences_settings_repository.dart';
import 'platform/storage/sqlite_user_data_store.dart';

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

  // The latest programme and session, so the app reopens at the programme
  // with today's sets (HE-1), e.g. after iOS ends it when camera access
  // changes.
  UserDataStore store;
  var notSaved = false;
  try {
    store = await SqliteUserDataStore.open();
  } catch (_) {
    // Without the database nothing outlives this run; the app still works
    // and says so. Delete-all still removes the unopened file.
    store = InMemoryUserDataStore(alsoDelete: SqliteUserDataStore.deleteFile);
    notSaved = true;
  }
  var stored = StoredAtStart(notSaved: notSaved);
  try {
    final programme = await store.latestProgramme();
    stored = StoredAtStart(
      programme: programme,
      latestSession: await store.latestSession(),
      setLevel: programme == null ? null : await store.setLevel(programme.id),
      notSaved: notSaved,
    );
  } catch (_) {
    // Unreadable records: start at the intake, as on a first launch.
  }

  runApp(
    ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settings),
        initialOnboardingProvider.overrideWithValue(onboarding),
        userDataStoreProvider.overrideWithValue(store),
        initialStoredDataProvider.overrideWithValue(stored),
        // O2 timing log: `null` (none) unless a recording build (D10).
        timingLogSinkProvider.overrideWithValue(devTimingLogSink()),
      ],
      child: const PostureCoachApp(),
    ),
  );
}
